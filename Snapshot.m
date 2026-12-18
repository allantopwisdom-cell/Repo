#import "Snapshot.h"
#include <sys/types.h>
#include <sys/sysctl.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <errno.h>
#include <unistd.h>
#include <math.h>

static NSString *problem(int e) {
    switch (e) {
        case ENOENT: return @"未找到";
        case EPERM: case EACCES: return @"权限不足";
        default: return [NSString stringWithFormat:@"不可读（%d）",e];
    }
}
static NSString *sysText(const char *key) {
    char buf[128]={0}; size_t n=sizeof(buf);
    if(sysctlbyname(key,buf,&n,NULL,0)) return problem(errno);
    if(!n || n>sizeof(buf) || buf[n-1]) return @"格式未知";
    return [NSString stringWithUTF8String:buf] ?: @"编码未知";
}
static id readJSON(NSString *path,Class kind,NSString **err) {
    int fd=open(path.fileSystemRepresentation,O_RDONLY|O_CLOEXEC|O_NONBLOCK|O_NOFOLLOW);
    if(fd<0){ *err=problem(errno); return nil; }
    struct stat s;
    if(fstat(fd,&s) || !S_ISREG(s.st_mode) || s.st_size<=0 || s.st_size>256*1024){
        close(fd); *err=@"文件类型或大小异常"; return nil;
    }
    NSMutableData *data=[NSMutableData dataWithLength:(NSUInteger)s.st_size+1];
    NSUInteger got=0;
    while(got<data.length) {
        ssize_t r=read(fd,(char *)data.mutableBytes+got,data.length-got);
        if(r<0 && errno==EINTR) continue;
        if(r<0){ *err=problem(errno); close(fd); return nil; }
        if(!r) break;
        got+=(NSUInteger)r;
    }
    close(fd);
    if(got!=(NSUInteger)s.st_size){*err=@"文件变化，请刷新"; return nil;}
    data.length=got;
    id obj=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if(![obj isKindOfClass:kind]){*err=@"JSON 结构异常"; return nil;}
    return obj;
}
static NSNumber *number(id obj,BOOL flag) {
    if(![obj isKindOfClass:NSNumber.class])return nil;
    if(!flag && CFGetTypeID((__bridge CFTypeRef)obj)==CFBooleanGetTypeID())return nil;
    double v=[obj doubleValue];
    return (isfinite(v) && v>=0 && v<=(flag?1:INT_MAX) && trunc(v)==v)?obj:nil;
}
static NSString *fmt(id item) {
    return [number(item,NO) stringValue] ?: @"未知";
}
static NSString *option(NSNumber *n) {
    return n?(n.boolValue?@"开启":@"关闭"):@"未知";
}
static NSString *compare(NSNumber *cfg, NSNumber *live) {
    if(!cfg || !live) return @"无法比对";
    return cfg.boolValue==live.boolValue?@"一致":@"不一致";
}
static NSString *moment(NSDate *d) {
    return [NSDateFormatter localizedStringFromDate:d dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterMediumStyle];
}
static NSString *recordTime(id value,NSDate *now,NSDate *boot) {
    if(![value isKindOfClass:NSString.class] || [value length]>64)return @"时间未知";
    NSISO8601DateFormatter *f=[NSISO8601DateFormatter new];
    NSDate *d=[f dateFromString:value];
    if(!d){f.formatOptions |= NSISO8601DateFormatWithFractionalSeconds; d=[f dateFromString:value];}
    if(!d)return @"时间未知";
    if([d timeIntervalSinceDate:now]>60)return @"时间在未来，请核对时钟";
    if(boot && [d compare:boot]==NSOrderedAscending)return [@"上次开机前 · " stringByAppendingString:moment(d)];
    return moment(d);
}
static NSString *mib(uint64_t bytes) {
    if(bytes && bytes<104858) return @"< 0.1 MiB";
    return [NSString stringWithFormat:@"%.1f MiB",bytes/1048576.0];
}
static NSString *protectedCount(NSArray *a, NSString *err) {
    if(!a)return err?:@"未知";
    NSMutableSet *unique=[NSMutableSet set];
    for(id item in a){
        if(![item isKindOfClass:NSString.class] || ![item length] || [item length]>512)return @"列表格式异常";
        [unique addObject:item];
    }
    return [NSString stringWithFormat:@"%lu 项（去重）",(unsigned long)unique.count];
}
static NSArray *summary(NSDictionary *s, NSString *se,NSDate *now,NSDate *boot) {
    if(!s)return @[@[@"状态记录",se?:@"未知"]];
    NSMutableArray *rows=[NSMutableArray arrayWithObject:@[@"记录时间",recordTime(s[@"takenAt"],now,boot)]];
    for(NSArray *pair in @[@[@"已应用",@"applied"],@[@"待处理",@"pending"],@[@"无法确认",@"unknown"],@[@"失败",@"failures"]]){
        [rows addObject:@[pair[0],fmt(s[pair[1]])]];
    }
    id version=s[@"version"];
    if([version isKindOfClass:NSString.class] && [version length]>0 && [version length]<=40)
        [rows addObject:@[@"记录中的版本",version]];
    return rows;
}
NSArray *STROSnapshot(void) {
    NSString *prefix=@"/var/mobile/Library/Preferences/dev.pear.swaptune.";
    NSString *ce=nil,*se=nil,*pe=nil;
    NSDictionary *cfg=readJSON([prefix stringByAppendingString:@"settings.json"],NSDictionary.class,&ce);
    NSDictionary *status=readJSON([prefix stringByAppendingString:@"status.json"],NSDictionary.class,&se);
    NSArray *list=readJSON([prefix stringByAppendingString:@"protect.json"],NSArray.class,&pe);
    int v=-1; size_t n=sizeof(v);
    int rc=sysctlbyname("kern.memorystatus_swap_all_apps",&v,&n,NULL,0);
    NSString *ve=rc?problem(errno):nil;
    NSNumber *live=(!rc && n==sizeof(v) && (v==0 || v==1))?@(v):nil;
    NSNumber *target=number(cfg[@"swap_all_apps"],YES);
    NSNumber *cap=number(cfg[@"capacity_mb"],NO);
    struct xsw_usage sw={0}; n=sizeof(sw);
    NSMutableArray *rows=[NSMutableArray array];
    if(sysctlbyname("vm.swapusage",&sw,&n,NULL,0)) {
        [rows addObject:@[@"Swap 用量",problem(errno)]];
    } else if(n!=sizeof(sw) || sw.xsu_used>sw.xsu_total || sw.xsu_avail>sw.xsu_total){
        [rows addObject:@[@"Swap 用量",@"返回值异常"]];
    } else {
        [rows addObjectsFromArray:@[@[@"已用",mib(sw.xsu_used)],@[@"当前总量",mib(sw.xsu_total)],@[@"可用",mib(sw.xsu_avail)]]];
    }
    [rows addObject:@[@"整应用换出",ve?:option(live)]];
    [rows addObject:@[@"与配置比对",compare(target,live)]];
    struct timeval start={0}; n=sizeof(start); NSDate *boot=nil;
    if(!sysctlbyname("kern.boottime",&start,&n,NULL,0) && n==sizeof(start) && start.tv_sec>0)
        boot=[NSDate dateWithTimeIntervalSince1970:start.tv_sec];
    NSDate *now=[NSDate date];
    NSString *capacity=cap?[NSString stringWithFormat:@"%@ MB",cap]:@"未知";
    return @[
       @[@"实时读数",rows,@"当前总量是系统报告的 Swap 空间。配置上限、磁盘文件大小和当前总量可能不同。"],
       @[@"SwapTune 配置",@[@[@"容量上限",ce?:capacity],@[@"整应用换出",ce?:option(target)],@[@"保护列表",protectedCount(list,pe)]],@"仅读取原包的 JSON 文件。列表项数不能证明进程已受保护。"],
       @[@"最近一次执行记录",summary(status,se,now,boot),@"记录可能已过期。仅凭这些数据无法判断后台服务是否仍在运行。"],
       @[@"本次采样",@[@[@"设备",sysText("hw.machine")],@[@"系统构建",sysText("kern.osversion")],@[@"采样时间",moment(now)]],@"下拉刷新。未找到或无权读取的值保留为未知。"]
    ];
}
