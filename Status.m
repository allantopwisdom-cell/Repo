#import <UIKit/UIKit.h>
#import "Snapshot.h"
@interface PSViewController : UIViewController
@end
@interface STROStatusController : PSViewController <UITableViewDelegate,UITableViewDataSource>
@property(nonatomic,strong) UITableView *list;
@property(nonatomic,copy) NSArray *sections;
@property(nonatomic) BOOL busy;
@end
@implementation STROStatusController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"SwapTune 状态";
    self.list=[[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.list.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    self.list.delegate=self;
    self.list.dataSource=self;
    self.list.refreshControl=[UIRefreshControl new];
    [self.list.refreshControl addTarget:self action:@selector(stroRefresh) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(stroRefresh)];
    [self.view addSubview:self.list];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self stroRefresh];
}
- (void)stroRefresh {
    if(self.busy)return;
    self.busy=YES;
    __weak typeof(self) weakSelf=self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSArray *snapshot=STROSnapshot();
        dispatch_async(dispatch_get_main_queue(),^{
            STROStatusController *controller=weakSelf;
            controller.sections=snapshot;
            controller.busy=NO;
            [controller.list reloadData];
            [controller.list.refreshControl endRefreshing];
        });
    });
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return self.sections.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)i { return [self.sections[i][1] count]; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)i { return self.sections[i][0]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)i { return self.sections[i][2]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"STROData"];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"STROData"];
    NSArray *row=self.sections[p.section][1][p.row];
    UIListContentConfiguration *config=[UIListContentConfiguration valueCellConfiguration];
    config.text=row[0]; config.secondaryText=row[1];
    config.textProperties.numberOfLines=0;
    config.secondaryTextProperties.numberOfLines=0;
    config.prefersSideBySideTextAndSecondaryText=YES;
    if([row[1] isEqual:@"不一致"])config.secondaryTextProperties.color=UIColor.systemOrangeColor;
    cell.contentConfiguration=config;
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    return cell;
}
@end
