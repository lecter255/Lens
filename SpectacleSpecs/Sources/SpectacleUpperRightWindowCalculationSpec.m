#import <XCTest/XCTest.h>

#import "Spectacle-Swift.h"
#import "SpectacleTestHelpers.h"
#import "SpectacleWindowPositionCalculator.h"

@interface SpectacleUpperRightWindowCalculationTests : XCTestCase
@end

@implementation SpectacleUpperRightWindowCalculationTests
{
  CGRect visibleFrameSourceScreen;
  CGRect visibleFrameDestinationScreen;
  SpectacleWindowPositionCalculator *windowPositionCalculator;
  NSMutableArray<NSString *> *calculationErrors;
}

- (void)setUp
{
  [super setUp];
  visibleFrameSourceScreen = CGRectMake(0.0f, 4.0f, 1440.0f, 873.0f);
  visibleFrameDestinationScreen = CGRectMake(0.0f, 4.0f, 1440.0f, 873.0f);
  // Collect JavaScript errors instead of failing inside the block, which would need to capture self.
  NSMutableArray<NSString *> *errors = [NSMutableArray new];
  calculationErrors = errors;
  windowPositionCalculator = [[SpectacleWindowPositionCalculator alloc] initWithErrorHandler:^(NSString *message) {
    [errors addObject:message];
  }];
}

- (void)tearDown
{
  XCTAssertEqualObjects(calculationErrors, @[], @"The window position calculation raised a JavaScript error");
  [super tearDown];
}

- (void)testCalculateAWindowsCGRectInTheUpperRightCornerOfTheScreen
{
  SpectacleWindowPositionCalculationResult *result = [windowPositionCalculator calculateWindowRect:CGRectMake(165.0f, 245.0f, 564.0f, 384.0f)
                                                                        visibleFrameOfSourceScreen:visibleFrameSourceScreen
                                                                   visibleFrameOfDestinationScreen:visibleFrameDestinationScreen
                                                                                            action:kSpectacleWindowActionUpperRight];
  SpectacleAssertEqualRects(result.windowRect, CGRectMake(720.0f, 441.0f, 720.0f, 436.0f));
}

- (void)testPressingAgainKeepsTheWindowAtOneHalf
{
  // Other sizes come from holding the shortcut's modifiers (see ResizeSession in SpectacleCore);
  // the calculation on its own always lands on 1/2.
  SpectacleWindowPositionCalculationResult *result = [windowPositionCalculator calculateWindowRect:CGRectMake(720.0f, 441.0f, 720.0f, 436.0f)
                                                                        visibleFrameOfSourceScreen:visibleFrameSourceScreen
                                                                   visibleFrameOfDestinationScreen:visibleFrameDestinationScreen
                                                                                            action:kSpectacleWindowActionUpperRight];
  SpectacleAssertEqualRects(result.windowRect, CGRectMake(720.0f, 441.0f, 720.0f, 436.0f));
}

@end
