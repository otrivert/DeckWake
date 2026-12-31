#import <Cocoa/Cocoa.h>
#import <IOBluetooth/IOBluetooth.h>
static NSData *layout(void){
 unsigned char bytes[]={5,1,9,5,161,1,133,1,5,9,25,1,41,12,21,0,37,1,117,1,149,12,129,2,117,4,149,1,129,3,5,1,9,48,9,49,21,129,37,127,117,8,149,2,129,2,192};
 return [NSData dataWithBytes:bytes length:sizeof(bytes)];
}
static NSDictionary *num(int n,int width){return @{@"DataElementType":@1,@"DataElementSize":@(width),@"DataElementValue":@(n)};}
static NSDictionary *flag(BOOL on){return @{@"DataElementType":@5,@"DataElementValue":@(on)};}
static NSData *uuid16(int n){uint16_t val=htons(n);return [NSData dataWithBytes:&val length:2];}
static NSArray *protocols(int port){return @[@[uuid16(0x100),num(port,2)],@[uuid16(0x11)]];}
static NSDictionary *service(void){
 return @{@"0001":@[uuid16(0x1124)],@"0004":protocols(17),@"0005":@[uuid16(0x1002)],
 @"0006":@[num(0x656e,2),num(106,2),num(256,2)],@"0009":@[@[uuid16(0x1124),num(0x101,2)]],
 @"000D":@[protocols(19)],@"0100":@"DeckWake Classic Gamepad",
 @"0201":num(0x111,2),@"0202":num(8,1),@"0203":num(0,1),@"0204":flag(YES),@"0205":flag(YES),
 @"0206":@[@[num(0x22,1),@{@"DataElementType":@4,@"DataElementValue":layout()}]],
 @"0207":@[@[num(0x409,2),num(256,2)]],@"020A":flag(YES),@"020B":num(0x101,2),@"020D":flag(NO),@"020E":flag(NO)};
}
static IOBluetoothSDPDataElement *child(IOBluetoothSDPDataElement *e,int i){
 NSArray *a=[e getArrayValue];return a.count>i?a[i]:nil;
}
static NSString *problem(IOBluetoothSDPServiceRecord *r){
 if(!r)return @"서비스 등록 실패";
 int ctrl=[child(child([r getAttributeDataElement:4],0),1) getNumberValue].intValue;
 int intr=[child(child(child([r getAttributeDataElement:13],0),0),1) getNumberValue].intValue;
 if(ctrl!=17||intr!=19)return [NSString stringWithFormat:@"HID 채널 불일치 (%d, %d)",ctrl,intr];
 id v=[child(child([r getAttributeDataElement:0x206],0),1) getValue];
 NSData *d=[v isKindOfClass:NSString.class]?[v dataUsingEncoding:NSUTF8StringEncoding]:v;
 if(![d isEqual:layout()])return @"게임패드 보고서 변환 실패";
 return nil;
}
