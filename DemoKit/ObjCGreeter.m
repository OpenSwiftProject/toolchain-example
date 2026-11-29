#import "ObjCGreeter.h"
#import <objc/runtime.h>

@implementation ObjCGreeter {
  NSString *_message;
  NSArray *_items;
}

- (instancetype)init {
  self = [super init];
  if (self) {
    _message = @"Hello from GNUstep Objective-C";
    _items = @[ @"NSString", @"NSArray", @"Blocks", @"Swift import" ];
  }
  return self;
}

- (const char *)messageCString {
  return [_message UTF8String];
}

- (NSUInteger)itemCount {
  return [_items count];
}

+ (const char *)classMessageCString {
  return "GNUstep class selector";
}

- (NSUInteger)add:(NSUInteger)lhs to:(NSUInteger)rhs {
  return lhs + rhs;
}

- (void)logFoundationObjects {
  void (^logger)(NSString *) = ^(NSString *label) {
    NSLog(@"%@: %@ (%lu items)", label, _message, (unsigned long)[_items count]);
  };
  logger(@"ObjCGreeter");
}

@end

const char *ObjCDemoClassName(Class cls) {
  return class_getName(cls);
}

static NSUInteger metadataProbeLiveCount;

@implementation ObjCMetadataProbe
- (instancetype)init {
  self = [super init];
  if (self) ++metadataProbeLiveCount;
  return self;
}
- (void)dealloc {
  --metadataProbeLiveCount;
}
@end

ObjCMetadataProbe *MakeObjCMetadataProbe(void) {
  return [[ObjCMetadataProbe alloc] init];
}

NSUInteger ObjCMetadataProbeLiveCount(void) {
  return metadataProbeLiveCount;
}
