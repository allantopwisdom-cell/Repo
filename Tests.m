#import "Snapshot.m"
#include <assert.h>
int main(void) {
 @autoreleasepool {
    assert(!number(@YES,NO));
    assert(!number(@(-1),NO));
    assert(!number(@(1.5),NO));
    assert(!number(@2,YES));
    assert(!number(@(-1),YES));
    assert([number(@0,YES) isEqual:@NO]);
    assert([problem(EPERM) isEqual:@"权限不足"]);
    assert([problem(EACCES) isEqual:@"权限不足"]);
    assert([fmt(@NO) isEqual:@"未知"]);
    assert([fmt(@0) isEqual:@"0"]);
    assert(!number(@"1",YES));
    assert(!number(NSNull.null,NO));
    assert([compare(number(@YES,YES),@1) isEqual:@"一致"]);
    assert([compare(@0,@1) isEqual:@"不一致"]);
    assert([compare(nil,@0) isEqual:@"无法比对"]);
    assert([mib(0) isEqual:@"0.0 MiB"]);
    assert([mib(134217728) isEqual:@"128.0 MiB"]);
    NSArray *a=@[@"id1",@"id1",@"id2"];
    assert([protectedCount(a,nil) hasPrefix:@"2 "]);
    assert([protectedCount(@[@42],nil) containsString:@"异常"]);
    NSDate *now=[NSDate dateWithTimeIntervalSince1970:1700000000];
    NSDate *boot=[now dateByAddingTimeInterval:-10];
    assert([recordTime(@"2022-01-01T00:00:00.000Z",now,boot) hasPrefix:@"上次开机前"]);
    assert([recordTime(@"2035-01-01T00:00:00Z",now,boot) containsString:@"未来"]);
    assert([recordTime(NSNull.null,now,boot) containsString:@"未知"]);
    assert([summary(@{},nil,now,boot)[1][1] isEqual:@"未知"]);
    NSString *err=nil;
    NSString *p=[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    assert(!readJSON(p,NSDictionary.class,&err) && [err isEqual:@"未找到"]);
    assert(!symlink("/dev/null",p.fileSystemRepresentation));
    assert(!readJSON(p,NSDictionary.class,&err));
    assert(!unlink(p.fileSystemRepresentation));
    assert([@"{bad" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:NULL]);
    assert(!readJSON(p,NSDictionary.class,&err));
    assert([@"{\"applied\":0,\"pending\":1}" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:NULL]);
    assert([summary(readJSON(p,NSDictionary.class,&err),nil,now,boot)[1][1] isEqual:@"0"]);
    assert(!readJSON(p,NSArray.class,&err));
    assert([[NSMutableData dataWithLength:262145] writeToFile:p atomically:YES]);
    assert(!readJSON(p,NSDictionary.class,&err));
    [[NSFileManager defaultManager] removeItemAtPath:p error:NULL];
    assert([STROSnapshot() count]==4);
    puts("PASS: Foundation reader, formatting, invalid input, timestamps, snapshot");
 }
 return 0;
}
