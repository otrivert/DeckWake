#import "record.h"
typedef IOBluetoothL2CAPChannel Channel;
static NSData *report(BOOL pressed){
 unsigned char p[]={0xa1,1,0,pressed?2:0,0,0};
 return [NSData dataWithBytes:p length:6];
}
static BOOL matches(NSString *saved,NSString *current,BOOL paired){
 return paired && saved.length && [saved isEqual:current];
}
@interface Classic:NSObject<NSApplicationDelegate,IOBluetoothL2CAPChannelDelegate,NSMenuDelegate>{
 IOBluetoothUserNotification *observer; NSString *watched; NSTimer *watchTimer;
 NSStatusItem *item; NSMenu *devices; NSMutableArray *history; NSString *summary;
 IOBluetoothSDPServiceRecord *record; IOBluetoothDevice *target;
 dispatch_queue_t worker; Channel *control,*interrupt; BOOL seen,busy; NSTimer *timer;
}
@end
@implementation Classic
-(void)note:(NSString*)s{
 [history addObject:[NSString stringWithFormat:@"%@  %@",[NSDateFormatter localizedStringFromDate:NSDate.date dateStyle:0 timeStyle:NSDateFormatterMediumStyle],s]];
 if(history.count>80)[history removeObjectAtIndex:0];
}
-(void)status:(NSString*)s symbol:(NSString*)symbol{
 summary=s;
 item.button.toolTip=[@"DeckWake · " stringByAppendingString:s];
 NSImage *image=[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:@"DeckWake"];
 image.template=YES;item.button.image=image;
 item.button.title=image?@"":@"DW";
}
-(NSString*)saved{return [NSUserDefaults.standardUserDefaults stringForKey:@"deckAddress"];}
-(NSMenuItem*)add:(NSMenu*)m title:(NSString*)s action:(SEL)a{
 NSMenuItem *entry=[m addItemWithTitle:s action:a keyEquivalent:@""];
 entry.target=self;entry.enabled=a!=NULL;return entry;
}
-(void)menuNeedsUpdate:(NSMenu*)m{
 [m removeAllItems];
 if(m==devices){
   for(IOBluetoothDevice *d in IOBluetoothDevice.pairedDevices){
     NSString *a=d.addressString;
     if(!d.isPaired||a.length<5)continue;
     NSMenuItem *row=[self add:m title:[NSString stringWithFormat:@"%@ · %@",d.name?:@"Bluetooth",[a substringFromIndex:a.length-5]] action:@selector(selectDeck:)];
     row.representedObject=d;
     row.state=matches(self.saved,a,YES)?NSControlStateValueOn:NSControlStateValueOff;
   }
   if(!m.numberOfItems)[self add:m title:@"페어링된 기기 없음" action:NULL];
   if(self.saved){[m addItem:NSMenuItem.separatorItem];[self add:m title:@"선택 지우기" action:@selector(selectDeck:)];}
   return;
 }
 [self add:m title:@"DeckWake   0.4" action:NULL];
 [self add:m title:summary?:@"준비 중" action:NULL];
 [m addItem:NSMenuItem.separatorItem];
 NSString *name=[NSUserDefaults.standardUserDefaults stringForKey:@"deckName"];
 NSMenuItem *w=[self add:m title:name?[name stringByAppendingString:@" 깨우기"]:@"Steam Deck 깨우기" action:@selector(wake:)];
 w.enabled=self.saved.length&&!busy;
 NSMenuItem *pick=[self add:m title:@"스팀덱 선택" action:NULL];
 pick.submenu=devices;pick.enabled=!busy;
 [m addItem:NSMenuItem.separatorItem];
 [self add:m title:@"진단 기록 복사" action:@selector(copyLog:)];
 [self add:m title:@"DeckWake 종료" action:@selector(quit:)];
}
-(void)quit:(id)sender{[NSApp terminate:nil];}
-(void)copyLog:(id)sender{
 [NSPasteboard.generalPasteboard clearContents];
 [NSPasteboard.generalPasteboard setString:[history componentsJoinedByString:@"\n"] forType:NSPasteboardTypeString];
}
-(void)selectDeck:(NSMenuItem*)sender{
 if(busy)return;
 IOBluetoothDevice *d=sender.representedObject;
 if(d&&(!d.isPaired||!d.addressString.length))return;
 [self stopWatch];[self reset];
 NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
 [prefs setObject:d.addressString forKey:@"deckAddress"];
 [prefs setObject:d?(d.name?:@"Steam Deck"):nil forKey:@"deckName"];
 [self status:d?@"깨우기 준비됨":@"먼저 스팀덱을 선택하세요" symbol:@"gamecontroller"];
}
-(void)applicationDidFinishLaunching:(NSNotification*)n{
 worker=dispatch_queue_create("DeckWake.channel",DISPATCH_QUEUE_SERIAL);
 history=[NSMutableArray array];
 item=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
 devices=[NSMenu new];devices.delegate=self;devices.autoenablesItems=NO;
 NSMenu *menu=[NSMenu new];menu.delegate=self;menu.autoenablesItems=NO;item.menu=menu;
 [self status:self.saved?@"깨우기 준비됨":@"먼저 스팀덱을 선택하세요" symbol:@"gamecontroller"];
}
-(void)wake:(id)sender{
 if(busy)return;
 IOBluetoothDevice *d=nil;
 for(IOBluetoothDevice *candidate in IOBluetoothDevice.pairedDevices){
   if(matches(self.saved,candidate.addressString,candidate.isPaired)){d=candidate;break;}
 }
 if(!d){[self status:@"페어링과 덱 선택을 확인하세요" symbol:@"exclamationmark.triangle"];return;}
 if(!record){
   record=[IOBluetoothSDPServiceRecord publishedServiceRecordWithDictionary:service()];
   NSString *err=problem(record);
   if(err){[record removeServiceRecord];record=nil;[self note:err];[self status:err symbol:@"exclamationmark.triangle"];return;}
   [self note:@"HID 서비스 준비 완료"];
 }
 [self stopWatch];[self reset];
 target=d;busy=YES;
 [self status:@"깨우기 요청 중" symbol:@"bolt.fill"];
 [self watch:d];
 timer=[NSTimer scheduledTimerWithTimeInterval:20 repeats:NO block:^(NSTimer *t){[self note:@"입력 채널 시간 초과"];[self reset];}];
 [self note:@"깨우기 시도"];
 NSTimer *attempt=timer;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,500*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
   if(self->timer==attempt&&self->busy)[self openPort:17];
 });
}
-(void)stopWatch{
 [watchTimer invalidate];watchTimer=nil;[observer unregister];observer=nil;watched=nil;
}
-(void)connected:(IOBluetoothUserNotification*)token device:(IOBluetoothDevice*)d{
 dispatch_async(dispatch_get_main_queue(),^{
   if(token!=self->observer||![self->watched isEqual:d.addressString]||self->seen)return;
   self->seen=YES;[self status:@"덱 Bluetooth 연결 감지" symbol:@"gamecontroller.fill"];[self note:@"선택한 덱의 Bluetooth 연결 감지 · 복귀 원인은 미확인"];
 });
}
-(void)watch:(IOBluetoothDevice*)d{
 watched=[d.addressString copy];seen=NO;
 observer=[IOBluetoothDevice registerForConnectNotifications:self selector:@selector(connected:device:)];
 [self note:d.isConnected?@"시작 시 Bluetooth 연결됨":@"시작 시 Bluetooth 미연결"];
 watchTimer=[NSTimer scheduledTimerWithTimeInterval:25 repeats:NO block:^(NSTimer *t){
   if(!self->seen)[self note:d.isConnected?@"25초 시점 Bluetooth 연결됨":@"25초 내 연결 미확인 · 덱에서 결과 확인"];
   if(!self->seen)[self status:d.isConnected?@"덱 Bluetooth 연결됨":@"복귀 미확인 · 다시 시도 가능" symbol:@"gamecontroller"];
   [self stopWatch];[self reset];[self->record removeServiceRecord];self->record=nil;
 }];
}
-(void)reset{
 [timer invalidate];timer=nil;busy=NO;
 Channel *i=interrupt,*c=control;
 interrupt=control=nil;target=nil;
 [i closeChannel];[c closeChannel];
}
-(void)fail:(NSString*)s code:(IOReturn)e{
 [self note:[NSString stringWithFormat:@"HID 입력 경로 · %@ (0x%08x)",s,e]];
 if(!seen)[self status:@"Bluetooth 연결 확인 중" symbol:@"bolt.fill"];[self reset];
}
-(void)openPort:(int)p{
 IOBluetoothDevice *d=target;
 NSTimer *attempt=timer;
 [self note:[NSString stringWithFormat:@"PSM %d 연결 요청",p]];
 dispatch_async(worker,^{
   @autoreleasepool{
     Channel *c=nil;
     IOReturn e=[d openL2CAPChannelSync:&c withPSM:p delegate:self];
     dispatch_async(dispatch_get_main_queue(),^{
       if(self->timer!=attempt||!self->busy){[c closeChannel];return;}
       if(e||!c){[self fail:p==17?@"제어 채널 확보 못함":@"입력 채널 확보 못함" code:e?:kIOReturnNotOpen];return;}
       if(c.PSM!=p||![c.device.addressString isEqual:d.addressString]||!d.isPaired){
         [c closeChannel];[self fail:@"채널 또는 대상 불일치" code:kIOReturnBadArgument];return;
       }
       if(p==17){self->control=c;[self note:@"제어 채널 연결"];[self openPort:19];}
       else {self->interrupt=c;[self note:@"입력 채널 연결"];[self send];}
     });
   }
 });
}
-(void)send{
 if(!target.isPaired||![interrupt.device.addressString isEqual:target.addressString]){[self reset];return;}
 for(NSData *p in @[report(NO),report(YES),report(NO)]){
 IOReturn e=[interrupt writeSync:(void*)p.bytes length:(UInt16)p.length];
 if(e){[self fail:@"입력 쓰기 실패" code:e];return;}}
 [timer invalidate];timer=nil;busy=NO;[self note:@"버튼 입력 쓰기 완료 · 실제 복귀는 덱에서 확인"];
}
-(void)l2capChannelClosed:(Channel*)c{
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self l2capChannelClosed:c];});return;}
 if(c==control||c==interrupt){[self note:@"채널 종료 · 다음 시도에 다시 연결"];[self reset];}
}
-(void)l2capChannelData:(Channel*)c data:(void*)data length:(size_t)n{
 if(!n)return;
 if(!NSThread.isMainThread){
   uint8_t first=*(uint8_t*)data;
   dispatch_async(dispatch_get_main_queue(),^{uint8_t cmd=first;[self l2capChannelData:c data:&cmd length:1];});return;
 }
 if(c!=control)return;
 uint8_t cmd=*(uint8_t*)data;
 if(cmd==0x15){[self reset];return;}
 if((cmd>>4)==1){[self note:cmd==0x13?@"HID 절전 신호":@"HID 제어 신호"];return;}
 if(cmd==0x41){NSData *p=report(NO);[c writeSync:(void*)p.bytes length:6];return;}
 if(cmd==0x60){uint8_t protocol[]={0xa0,1};[c writeSync:protocol length:2];return;}
 uint8_t reply=cmd==0x71?0:3;
 [c writeSync:&reply length:1];
}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)a{return NO;}
-(void)applicationWillTerminate:(NSNotification*)n{[self stopWatch];[self reset];[record removeServiceRecord];}
@end
int main(int argc,char **argv){@autoreleasepool{
 if(argc==2&&!strcmp(argv[1],"--self-test")){
 NSMutableDictionary *m=[NSMutableDictionary dictionary];
 for(NSString *k in service())m[@(strtol(k.UTF8String,NULL,16))]=[IOBluetoothSDPDataElement withElementValue:service()[k]];
 assert(!problem([IOBluetoothSDPServiceRecord withServiceDictionary:m device:nil]));
 m[@4]=[IOBluetoothSDPDataElement withElementValue:protocols(4097)];
 assert(problem([IOBluetoothSDPServiceRecord withServiceDictionary:m device:nil]));
 assert(report(YES).length==6&&memcmp(report(YES).bytes,"\xa1\x01\x00\x02\x00\x00",6)==0);
 assert(matches(@"A",@"A",YES)&&!matches(@"A",@"B",YES)&&!matches(@"A",@"A",NO)&&!matches(nil,nil,YES));
 puts("PASS remembered device filter");
 puts("PASS SDP, PSM conflict, HID input");return 0;}
 [NSApplication sharedApplication];Classic *delegate=[Classic new];NSApp.delegate=delegate;[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];[NSApp run];return 0;
}}
