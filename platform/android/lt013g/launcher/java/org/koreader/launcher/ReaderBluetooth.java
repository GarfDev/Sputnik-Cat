package org.koreader.launcher;

import android.app.Activity;
import android.bluetooth.*;
import android.content.*;
import android.os.*;
import android.view.*;
import android.widget.*;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import java.util.*;
import org.garfreader.platform.Profiles;
import static org.koreader.launcher.BtState.Action;
import static android.bluetooth.BluetoothDevice.*;

public final class ReaderBluetooth extends Activity {
 private ReaderTheme colors;
 private BluetoothAdapter adapter;
 private LinearLayout page;
 private ScrollView scroll;
 private final Handler handler=new Handler();
 private final Map<Integer,BluetoothProfile> proxies=new HashMap<>();
 private final Map<String,BluetoothDevice> found=new LinkedHashMap<>();
 private final Map<String,BluetoothDevice> paired=new LinkedHashMap<>();
 private final Set<String> acl=new HashSet<>();
 private final Set<Integer> requested=new HashSet<>();
 private final BtState state=new BtState();
 private static final LinkedHashSet<String> history=new LinkedHashSet<>();
 private int hid=-1;
 private boolean visible,registered,scanning,platform;
 private long scanUntil;
 private BluetoothDevice selected;
 private boolean confirming;
 private String last="";
 private BluetoothProfile.ServiceListener listener;
 private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
 private void full(){getWindow().getDecorView().setSystemUiVisibility(5894);}
 @Override public void onWindowFocusChanged(boolean focus){super.onWindowFocusChanged(focus);if(focus)full();}
 @Override public boolean dispatchKeyEvent(KeyEvent e){return ReaderTheme.volume(e)||super.dispatchKeyEvent(e);}
 @Override protected void onCreate(Bundle bundle){
  super.onCreate(bundle);
  colors=ReaderTheme.apply(this);full();
  getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE|WindowManager.LayoutParams.FLAG_FULLSCREEN);
  scroll=new ScrollView(this);scroll.setBackgroundColor(colors.paper);
  page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);
  page.setPadding(dp(16),dp(18),dp(16),dp(20));scroll.addView(page);setContentView(scroll);
  state.recent.addAll(history);
  try{hid=Profiles.hid();platform=true;}catch(LinkageError missing){platform=false;}
 }
 private LinearLayout row(){
  LinearLayout r=new LinearLayout(this);r.setGravity(Gravity.CENTER_VERTICAL);page.addView(r,-1,-2);return r;
 }
 private TextView text(String value,int size){
  TextView t=new TextView(this);t.setText(value);t.setTextSize(size);t.setTextColor(colors.ink);
  t.setPadding(dp(6),dp(8),dp(6),dp(8));page.addView(t,-1,-2);return t;
 }
 private void button(LinearLayout row,String value,boolean primary,Runnable click){
  TextView t=new TextView(this);t.setText(value);t.setTextSize(16);t.setGravity(Gravity.CENTER);
  t.setTextColor(primary?colors.paper:colors.ink);t.setPadding(dp(5),dp(9),dp(5),dp(9));t.setMinHeight(dp(48));
  GradientDrawable bg=new GradientDrawable();bg.setColor(primary?colors.olive:colors.soft);bg.setCornerRadius(dp(9));
  t.setBackground(bg);t.setFocusable(true);t.setOnClickListener(v->guard(click));
  LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,-2,1);int m=dp(3);lp.setMargins(m,m,m,m);row.addView(t,lp);
 }
 private void guard(Runnable action){
  try{action.run();}
  catch(SecurityException denied){failure("Không đủ quyền Bluetooth. Bạn vẫn có thể đọc sách.");}
  catch(LinkageError unsupported){platform=false;failure("Bản ROM thiếu dịch vụ điều khiển Bluetooth.");}
  catch(RuntimeException unavailable){failure("Bluetooth chưa sẵn sàng. Hãy thử lại.");}
 }
 private void failure(String error){
  state.end(error);confirming=false;last="";page.removeAllViews();navigation();
  text(error,17);button(row(),"Thử lại",false,()->{adapter=BluetoothAdapter.getDefaultAdapter();refresh(true);});
 }
 private void navigation(){
  Sputnik.title(text("",25), "   /   Kết nối");
  LinearLayout tabs=row();
  button(tabs,"Wi-Fi",false,()->{ReaderWifi.openWifi(this);finish();});
  button(tabs,"Bluetooth",true,()->{selected=null;confirming=false;refresh(true);});
  button(tabs,"Về đọc",false,this::finish);
 }
 private String blocked(){
  if(checkSelfPermission(android.Manifest.permission.ACCESS_COARSE_LOCATION)!=0)
   return "Thiếu quyền quét thiết bị gần đây. Bạn vẫn dùng được danh sách đã ghép đôi.";
  if(android.provider.Settings.Secure.getInt(getContentResolver(),android.provider.Settings.Secure.LOCATION_MODE,-1)==0)
   return "Vị trí đang tắt. Chưa thể tìm thiết bị mới.";
  return null;
 }
 private void scan(){
  if(!adapter.isEnabled()||state.busy())return;
  String error=blocked();
  if(error!=null){found.clear();state.message=error;refresh(true);return;}
  if(adapter.isDiscovering()){state.message="Đang có lượt quét. Hãy chờ kết thúc.";refresh(true);return;}
  found.clear();
  scanning=adapter.startDiscovery();
  scanUntil=SystemClock.elapsedRealtime()+30000;
  state.message=scanning?"Đang tìm thiết bị…":"Không thể bắt đầu quét. Hãy thử lại.";
  refresh(true);
 }
 private void stopScan(){
  boolean own=scanning;scanning=false;
  if(own&&adapter!=null&&adapter.isDiscovering())adapter.cancelDiscovery();
 }
 private void power(boolean on){
  if(state.busy())return;
  stopScan();
  boolean sent=on?adapter.enable():adapter.disable();
  if(sent)state.begin(on?Action.ON:Action.OFF,"",-1,SystemClock.elapsedRealtime(),on?"Đang bật Bluetooth…":"Đang tắt Bluetooth…");
  else state.end("Không thể đổi trạng thái Bluetooth. Hãy thử lại.");
  refresh(true);
 }
 private int[] services(){return hid<0?new int[]{2,1}:new int[]{2,1,hid};}
 private String service(int id){return id==2?"Âm thanh":id==1?"Đàm thoại":"Bàn phím / chuột";}
 private int connection(BluetoothDevice d,int id){
  BluetoothProfile p=proxies.get(id);
  if(p==null)return -1;
  try{return p.getConnectionState(d);}catch(RuntimeException e){return -1;}
 }
 private String status(BluetoothDevice d){
  List<String> links=new ArrayList<>();boolean unknown=false;int moving=0;
  for(int id:services()){
   int s=connection(d,id);
   if(s==BluetoothProfile.STATE_CONNECTED)links.add(service(id));
   else if(s<0)unknown=true;
   else if(s!=0)moving=s;
  }
  if(!links.isEmpty())return "Đã kết nối · "+android.text.TextUtils.join(", ",links);
  if(moving!=0)return BtState.connection(moving);
  if(acl.contains(d.getAddress()))return "Có liên kết Bluetooth · Chưa xác nhận dịch vụ";
  return unknown?"Chưa rõ trạng thái dịch vụ":"Chưa kết nối dịch vụ đã kiểm tra";
 }
 private String name(BluetoothDevice d){return BtState.safeName(d.getName(),d.getAddress());}
 private boolean supports(BluetoothDevice device,int id){
  ParcelUuid[] uuids=device.getUuids();
  if(uuids==null||uuids.length==0)return true;
  for(ParcelUuid item:uuids){
   String u=item.toString().toLowerCase(Locale.ROOT);
   if(id==2&&u.startsWith("0000110b-"))return true;
   if(id==1&&(u.startsWith("00001108-")||u.startsWith("0000111e-")))return true;
   if(id==hid&&(u.startsWith("00001124-")||u.startsWith("00001812-")))return true;
  }
  return false;
 }
 private void request(BluetoothDevice d,Action action,int service){
  if(state.busy()||selected!=d||!adapter.isEnabled())return;
  int bond=d.getBondState();
  if(action==Action.PAIR?bond!=BOND_NONE:bond!=BOND_BONDED){state.end("Trạng thái đã đổi. Kiểm tra lại thiết bị.");refresh(true);return;}
  stopScan();boolean ok=false;
  if(action==Action.PAIR)ok=d.createBond();
  else if(platform&&action==Action.FORGET&&confirming){confirming=false;ok=Profiles.forget(d);}
  else if(platform&&(action==Action.CONNECT||action==Action.DISCONNECT)){
   boolean connect=action==Action.CONNECT;
   if(connection(d,service)==(connect?0:2))ok=Profiles.change(proxies.get(service),d,connect);
  }
  if(!ok)state.end("Không thực hiện được yêu cầu. Kiểm tra thiết bị và thử lại.");
  else state.begin(action,d.getAddress(),service,SystemClock.elapsedRealtime(),
    action==Action.PAIR?"Đang ghép đôi. Chỉ xác nhận nếu đúng thiết bị và mã.":
    action==Action.FORGET?"Đang quên thiết bị…":action==Action.CONNECT?"Đang kết nối…":"Đang ngắt kết nối…");
  refresh(true);
 }
 private void card(BluetoothDevice d,boolean saved){
  String subtitle=saved?status(d):d.getBondState()==BOND_BONDING?"Đang ghép đôi…":"Chưa ghép đôi";
  button(row(),name(d)+"\n"+subtitle,false,()->{selected=d;confirming=false;refresh(true);});
 }
 private void details(BluetoothDevice d){
  button(row(),"‹ Danh sách thiết bị",false,()->{selected=null;confirming=false;refresh(true);});
  text(name(d),21);int bond=d.getBondState();
  if(bond!=BOND_BONDED){
   text(bond==BOND_BONDING?"Đang chờ ghép đôi":"Chưa ghép đôi",16);
   if(!state.busy()&&bond==BOND_NONE){
    text("Chỉ ghép đôi khi bạn nhận ra thiết bị này. So sánh mã trên hai máy nếu được yêu cầu.",15);
    button(row(),"Ghép đôi",true,()->request(d,Action.PAIR,-1));
   }
   return;
  }
  text("Đã ghép đôi",16);text(status(d),16);
  if(state.busy())return;
  if(!platform){text("Kết nối lại, ngắt và quên thiết bị cần bản ROM Sputnik Cat có dịch vụ Bluetooth.",16);return;}
  if(confirming){
   text("Quên thiết bị này? Lần sau bạn cần ghép đôi lại.",17);
   LinearLayout r=row();button(r,"Giữ lại",false,()->{confirming=false;refresh(true);});
   button(r,"Xác nhận quên",true,()->request(d,Action.FORGET,-1));return;
  }
  int available=0;
  for(int id:services()){
   int value=connection(d,id);
   if(value<0||value==0&&!supports(d,id))continue;
   available++;
   if(value==2||value==0)button(row(),(value==2?"Ngắt · ":"Kết nối lại · ")+service(id),value==0,
     ()->request(d,value==2?Action.DISCONNECT:Action.CONNECT,id));
   else text(service(id)+" · "+BtState.connection(value),16);
  }
  if(available==0)text("Chưa có dịch vụ tương thích hoặc dịch vụ đang khởi động.",15);
  button(row(),"Quên thiết bị",false,()->{confirming=true;refresh(true);});
 }
 private void render(int power){
  page.removeAllViews();navigation();
  if(adapter==null){text("Không tìm thấy bộ điều khiển Bluetooth.",18);return;}
  boolean on=power==BluetoothAdapter.STATE_ON;
  if(!state.message.isEmpty())text(state.message,16).setTextColor(colors.olive);
  if(on&&selected!=null){details(selected);return;}
  if(!on&&power!=BluetoothAdapter.STATE_OFF){text("Bluetooth đang chuyển trạng thái…",17);return;}
  LinearLayout top=row();
  if(!state.busy()){
   button(top,on?"Tắt Bluetooth":"Bật Bluetooth",!on,()->power(!on));
   if(on)button(top,scanning?"Dừng quét":"Quét lại",true,()->{
    if(scanning){stopScan();state.message="Đã dừng quét.";refresh(true);}else scan();
   });
  }
  if(!on){text("Bluetooth đang tắt. Bạn vẫn có thể đọc sách.",17);return;}
  List<String> recent=new ArrayList<>(state.recent);Collections.reverse(recent);
  recent.retainAll(paired.keySet());
  if(!recent.isEmpty()){
   text("Gần đây · đã ghép đôi",18);
   for(String a:recent)card(paired.get(a),true);
  }
  if(paired.size()>recent.size()||paired.isEmpty())text("Đã ghép đôi",18);
  for(BluetoothDevice d:paired.values())if(!recent.contains(d.getAddress()))card(d,true);
  if(paired.isEmpty())text("Chưa có thiết bị đã ghép đôi.",15);
  text("Mới tìm thấy",18);
  String error=blocked();
  if(error!=null){text(error,15);return;}
  if(found.isEmpty())text(scanning?"Đang tìm…":"Đặt thiết bị ở chế độ ghép đôi rồi chọn Quét lại.",15);
  for(BluetoothDevice d:found.values())card(d,false);
 }
 private void refresh(boolean reset){
  if(!visible)return;
  int power=adapter==null?-1:adapter.getState();
  boolean on=power==BluetoothAdapter.STATE_ON;
  paired.clear();
  if(on){
   Set<BluetoothDevice> bonds=adapter.getBondedDevices();
   if(bonds!=null)for(BluetoothDevice d:bonds)paired.put(d.getAddress(),d);
   found.keySet().removeAll(paired.keySet());
   if(blocked()!=null){stopScan();found.clear();if(selected!=null&&selected.getBondState()==BOND_NONE)selected=null;}
   for(int id:services())if(requested.add(id))adapter.getProfileProxy(this,listener,id);
  }else{selected=null;confirming=false;scanning=false;found.clear();acl.clear();}
  long now=SystemClock.elapsedRealtime();
  if(scanning&&now>=scanUntil){stopScan();state.message="Hết thời gian tìm. Hãy quét lại.";}
  if(state.busy()){
   BluetoothDevice target=state.target.isEmpty()?null:adapter.getRemoteDevice(state.target);
   int b=target==null?-1:target.getBondState();
   boolean forgetting=state.action==Action.FORGET;
   state.check(now,on,power==BluetoothAdapter.STATE_OFF,b==BOND_BONDED,b==BOND_NONE,
       target==null||!on?-1:connection(target,state.profile));
   if(forgetting&&!state.busy()&&b==BOND_NONE){selected=null;confirming=false;}
  }
  if(on)state.recent.retainAll(paired.keySet());
  if(on){history.clear();history.addAll(state.recent);}
  StringBuilder snapshot=new StringBuilder().append(power).append(state.message).append(state.action).append(scanning).append(confirming);
  if(on)snapshot.append(blocked()).append(proxies.keySet()).append(state.recent);
  for(BluetoothDevice d:paired.values())snapshot.append(d.getAddress()).append(name(d)).append(status(d));
  for(BluetoothDevice d:found.values())snapshot.append(d.getAddress()).append(name(d)).append(d.getBondState());
  if(selected!=null)snapshot.append(selected.getAddress()).append(selected.getBondState());
  if(!reset&&last.equals(snapshot.toString()))return;
  last=snapshot.toString();if(reset)scroll.scrollTo(0,0);render(power);
 }
 private final Runnable tick=new Runnable(){
  public void run(){if(visible){guard(()->refresh(false));handler.postDelayed(this,2000);}}
 };
 private final BroadcastReceiver events=new BroadcastReceiver(){
  public void onReceive(Context c,Intent i){if(visible)guard(()->{
   String a=i.getAction();BluetoothDevice d=i.getParcelableExtra(EXTRA_DEVICE);
   if(ACTION_FOUND.equals(a)&&scanning&&d!=null&&blocked()==null&&found.size()<64)found.put(d.getAddress(),d);
   if(BluetoothAdapter.ACTION_DISCOVERY_FINISHED.equals(a)&&scanning&&!adapter.isDiscovering()){
    scanning=false;state.message="Đã quét xong.";
   }
   if(d!=null){
    String address=d.getAddress();
    if(ACTION_ACL_CONNECTED.equals(a)){acl.add(address);if(d.getBondState()==BOND_BONDED)state.remember(address);}
    if(ACTION_ACL_DISCONNECTED.equals(a))acl.remove(address);
    if(ACTION_BOND_STATE_CHANGED.equals(a)){
     if(d.getBondState()==BOND_BONDED)state.remember(address);
     if(d.getBondState()==BOND_NONE)confirming=false;
     if(d.getBondState()==BOND_NONE&&state.action==Action.PAIR&&address.equals(state.target))state.end("Ghép đôi bị từ chối hoặc không thành công.");
    }
   }
   refresh(false);
  });}
 };
 @Override protected void onStart(){
  super.onStart();visible=true;
  listener=new BluetoothProfile.ServiceListener(){
   public void onServiceConnected(int id,BluetoothProfile proxy){
    if(!visible||this!=listener){
     try{if(adapter!=null)adapter.closeProfileProxy(id,proxy);}catch(RuntimeException ignored){}
     return;
    }
    guard(()->{proxies.put(id,proxy);refresh(false);});
   }
   public void onServiceDisconnected(int id){if(this==listener)proxies.remove(id);}
  };
  guard(()->{
   adapter=BluetoothAdapter.getDefaultAdapter();
   IntentFilter f=new IntentFilter();
   for(String a:new String[]{BluetoothAdapter.ACTION_STATE_CHANGED,BluetoothAdapter.ACTION_DISCOVERY_FINISHED,
       ACTION_FOUND,ACTION_ACL_CONNECTED,ACTION_ACL_DISCONNECTED,ACTION_BOND_STATE_CHANGED})f.addAction(a);
   registerReceiver(events,f);registered=true;refresh(true);
  });
  handler.postDelayed(tick,2000);
 }
 @Override protected void onResume(){super.onResume();ReaderCover.resume(this);full();if(visible)guard(()->refresh(true));}
 @Override protected void onPause(){confirming=false;super.onPause();}
 @Override protected void onStop(){
  visible=false;handler.removeCallbacks(tick);confirming=false;
  if(registered){unregisterReceiver(events);registered=false;}
  try{stopScan();}catch(RuntimeException ignored){}
  for(Map.Entry<Integer,BluetoothProfile> e:proxies.entrySet()){
   try{adapter.closeProfileProxy(e.getKey(),e.getValue());}catch(RuntimeException ignored){}
  }
  proxies.clear();requested.clear();acl.clear();super.onStop();
 }
 @Override public void onBackPressed(){if(selected!=null){selected=null;confirming=false;guard(()->refresh(true));}else finish();}
}
