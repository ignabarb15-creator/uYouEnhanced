#import "uYouPlus.h"

// Since October 2026, Home has a row of tabs at the top: Home, Subs, Music, Live,
// Podcasts... This leaves only Home and Subs.

@interface YTIBrowseEndpoint (HomeTabs)
@property (nonatomic, copy) NSString *browseId;
@end

@interface YTICommand (HomeTabs)
@property (nonatomic, strong) YTIBrowseEndpoint *browseEndpoint;
@end

@interface YTITabRenderer : NSObject
@property (nonatomic, copy) NSString *tabIdentifier;
@property (nonatomic, copy) NSString *targetId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, strong) YTICommand *endpoint;
@property (nonatomic) BOOL selected;
@end

@interface YTIBrowseTabSupportedRenderers : NSObject
@property (nonatomic, strong) YTITabRenderer *tabRenderer;
@property (nonatomic, readonly) BOOL hasTabRenderer;
@end

@interface YTISingleColumnBrowseResultsRenderer : NSObject
@property (nonatomic, strong) NSMutableArray<YTIBrowseTabSupportedRenderers *> *tabsArray;
@end

static BOOL UYTTabMatches(YTITabRenderer *tab, NSString *browseId, NSArray<NSString *> *titles) {
    for (NSString *value in @[tab.endpoint.browseEndpoint.browseId ?: @"", tab.tabIdentifier ?: @"", tab.targetId ?: @""]) {
        if ([value rangeOfString:browseId options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    }
    for (NSString *title in titles) {
        if (tab.title && [tab.title caseInsensitiveCompare:title] == NSOrderedSame) return YES;
    }
    return NO;
}

static void UYTKeepOnlyHomeAndSubs(YTISingleColumnBrowseResultsRenderer *model) {
    if (![model respondsToSelector:@selector(tabsArray)]) return;
    NSMutableArray<YTIBrowseTabSupportedRenderers *> *tabs = model.tabsArray;
    if (tabs.count < 3) return;

    __block BOOL hasHome = NO, hasSubs = NO;
    NSMutableIndexSet *others = [NSMutableIndexSet indexSet];
    [tabs enumerateObjectsUsingBlock:^(YTIBrowseTabSupportedRenderers *item, NSUInteger index, BOOL *stop) {
        YTITabRenderer *tab = item.hasTabRenderer ? item.tabRenderer : nil;
        if (tab && UYTTabMatches(tab, @"what_to_watch", @[@"Home", @"Inicio"])) {
            hasHome = YES;
        } else if (tab && UYTTabMatches(tab, @"FEsubscriptions", @[@"Subs", @"Subscriptions", @"Suscripciones"])) {
            hasSubs = YES;
        } else if (!tab.selected) {
            [others addIndex:index];
        }
    }];
    // Channels and other pages have tabs like these too. Only Home has both.
    if (hasHome && hasSubs) [tabs removeObjectsAtIndexes:others];
}

%group gOnlyHomeAndSubsTabs
%hook YTHomeTabsViewController
- (void)updateWithModel:(YTISingleColumnBrowseResultsRenderer *)model isDefaultModel:(BOOL)isDefault reloadContentViewControllers:(BOOL)reload {
    @try {
        UYTKeepOnlyHomeAndSubs(model);
    } @catch (NSException *e) {}
    %orig;
}
%end
%end

%ctor {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (![defaults objectForKey:kOnlyHomeAndSubsTabs]) [defaults setBool:YES forKey:kOnlyHomeAndSubsTabs];
    if (IS_ENABLED(kOnlyHomeAndSubsTabs) &&
        [%c(YTHomeTabsViewController) instancesRespondToSelector:@selector(updateWithModel:isDefaultModel:reloadContentViewControllers:)]) {
        %init(gOnlyHomeAndSubsTabs);
    }
}
