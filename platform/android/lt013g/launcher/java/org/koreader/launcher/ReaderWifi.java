package org.koreader.launcher;

import android.app.Activity;
import android.content.*;
import android.os.*;
import android.net.*;
import android.net.wifi.*;
import android.view.*;
import android.widget.*;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import java.util.*;
import static org.koreader.launcher.NetworkRules.*;

public final class ReaderWifi extends Activity {
 private WifiManager wifi;
 private LinearLayout page;
 private TextView status,field,key;
 private final Handler handler=new Handler();
 private int ink,paper,olive,soft;
 private ScrollView scroll;
 private boolean listening;
 private static final String DENIED="Thiếu quyền quét Wi-Fi. Nhập tên mạng hoặc đọc ngoại tuyến.";
 private static final String LOCATION="Vị trí đang tắt. Nhập tên mạng hoặc đọc ngoại tuyến.";
 private static final String FAILED="Chưa quét được. Nhập tên mạng hoặc đọc ngoại tuyến.";
 private String scanBlock(){
  try {
   if(checkSelfPermission(android.Manifest.permission.ACCESS_COARSE_LOCATION)!=0)return DENIED;
   int mode=android.provider.Settings.Secure.getInt(getContentResolver(),android.provider.Settings.Secure.LOCATION_MODE,-1);
   return mode==0?LOCATION:null;
  }catch(SecurityException e){return DENIED;}
 }
 @Override public boolean dispatchKeyEvent(KeyEvent e){return ReaderTheme.volume(e)||super.dispatchKeyEvent(e);}
 private boolean editing,manual,secure,password,show,upper,symbols,forget;
 private String name="",secretText="";
 private boolean freshSecret,waitingForReauth,scanReadBlocked;
 private int active=-1;
 private final Runnable expired=()->safe(()->{if(active>=0) fail("Chưa kết nối được. Kiểm tra sóng và thử lại.");});
 private final Runnable scanEnd=()->safe(()->{if(!editing) list("Chưa có kết quả mới. Hãy quét lại.");});
 public static void openWifi(Activity a) {
  a.runOnUiThread(()->a.startActivity(new Intent(a,ReaderWifi.class).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)));
 }
 private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
 private void full(){getWindow().getDecorView().setSystemUiVisibility(5894);}
 @Override public void onWindowFocusChanged(boolean focus){super.onWindowFocusChanged(focus);if(focus)full();else if(show){show=false;refresh();}}
 @Override protected void onCreate(Bundle state){
  super.onCreate(state);
  getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE|WindowManager.LayoutParams.FLAG_FULLSCREEN);
  getWindow().setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_HIDDEN);
  full();
  wifi=(WifiManager)getApplicationContext().getSystemService(WIFI_SERVICE);
  ReaderTheme colors=ReaderTheme.apply(this);ink=colors.ink;paper=colors.paper;olive=colors.olive;soft=colors.soft;
  scroll=new ScrollView(this);scroll.setBackgroundColor(paper);
  page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);
  page.setPadding(dp(15),dp(20),dp(15),dp(20));scroll.addView(page);setContentView(scroll);
 }
 private void safe(Runnable action){
  try{action.run();}
  catch(SecurityException e){fallback("Không có quyền thực hiện thao tác Wi-Fi. Bạn có thể nhập tay hoặc đọc ngoại tuyến.");}
  catch(RuntimeException e){fallback("Không truy cập được Wi-Fi. Bạn vẫn có thể đọc ngoại tuyến.");}
 }
 private void fallback(String msg){
  cancel();editing=false;header(msg);options();
 }
 private void options(){
  button(row(),"Nhập tên mạng khác",false,()->edit("",true,true));
  button(row(),"Đọc ngoại tuyến",false,this::finish);
 }
 private void clearSecret(){
  show=false;secretText="";
  if(key!=null){key.setText("");key=null;}
 }
 private void showBlock(String text){
  scanReadBlocked=true;
  handler.removeCallbacks(scanEnd);
  status.setText(text);
 }
 private LinearLayout row(){
  LinearLayout r=new LinearLayout(this);r.setGravity(Gravity.CENTER_VERTICAL);
  page.addView(r,-1,-2);return r;
 }
 private TextView label(String text,int size){
  TextView t=new TextView(this); t.setText(text);t.setTextSize(size);t.setTextColor(ink);
  t.setPadding(dp(6),dp(8),dp(6),dp(8));page.addView(t,-1,-2);return t;
 }
 private TextView button(LinearLayout r,String s,boolean primary,Runnable tap){
  TextView t=new TextView(this);t.setText(s);t.setTextSize(16);t.setGravity(Gravity.CENTER);
  t.setPadding(dp(2),dp(8),dp(2),dp(8));t.setMinHeight(dp(46));
  t.setTextColor(primary?paper:ink);t.setFocusable(true);
  GradientDrawable shape=new GradientDrawable();shape.setCornerRadius(dp(9));shape.setColor(primary?olive:soft);
  t.setBackground(shape); t.setOnClickListener(v->safe(tap));
  LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(0,-2,1);int m=dp(3);p.setMargins(m,m,m,m);r.addView(t,p);return t;
 }
 private void header(String msg){
  if(key!=null){key.setText("");key=null;}
  page.removeAllViews();scroll.scrollTo(0,0);
  Sputnik.title(label("",25), editing ? "   /   Wi-Fi" : "   /   Kết nối");
  if(!editing){
   LinearLayout tabs=row();
   button(tabs,"Wi-Fi",true,this::scan);
   button(tabs,"Bluetooth",false,()->{cancel();startActivity(new Intent(this,ReaderBluetooth.class));finish();});
   button(tabs,"Về đọc",false,this::finish);
  }
  status=label(msg,16);status.setTextColor(olive);
 }
 private String current(){
  if(!wifi.isWifiEnabled())return "Wi-Fi đang tắt";
  WifiInfo i=wifi.getConnectionInfo();
  return i!=null&&i.getIpAddress()!=0?"Đã nối mạng nội bộ · "+plain(i.getSSID()):"Chưa kết nối";
 }
 private void list(String msg){
  editing=false;scanReadBlocked=false;clearSecret();header(msg);
  LinearLayout r=row();
  button(r,"Tắt Wi-Fi",false,()->{if(!wifi.isWifiEnabled()||wifi.setWifiEnabled(false)) finish();else status.setText("Không tắt được Wi-Fi.");});
  button(r,"Quét lại",true,this::scan);
  options();
  if(wifi==null){status.setText("Máy không có Wi-Fi.");return;}
  if(!wifi.isWifiEnabled()){status.setText("Wi-Fi đang tắt");button(row(),"Bật Wi-Fi",true,()->{status.setText(wifi.setWifiEnabled(true)?"Đang bật Wi-Fi…":"Không bật được Wi-Fi.");});return;}
  String blocked=scanBlock();
  if(blocked!=null){showBlock(msg.isEmpty()?blocked:msg+" · "+blocked);return;}
  if(msg.isEmpty())status.setText(current());
  Map<String,ScanResult> seen=new LinkedHashMap<>();
  List<ScanResult> results;
  try{results=wifi.getScanResults();}
  catch(SecurityException e){showBlock(DENIED);return;}
  catch(RuntimeException e){showBlock(FAILED);return;}
  if(results!=null)for(ScanResult a:results){
   if(a.SSID==null||a.SSID.isEmpty())continue;
   String k=a.SSID+"\n"+kind(a.capabilities);
   if(!seen.containsKey(k)||seen.get(k).level<a.level)seen.put(k,a);
  }
  if(seen.isEmpty())label("Chưa thấy mạng. Quét lại hoặc nhập tên mạng.",15);
  for(ScanResult a:seen.values()){
   int k=kind(a.capabilities);
   String info=(k==0?"Mở":k==1?"Có mật khẩu":"Không hỗ trợ")+" · "+(WifiManager.calculateSignalLevel(a.level,4)+1)+"/4";
   button(row(),a.SSID+"   ·   "+info,false,()->{if(k<0)status.setText("Chỉ hỗ trợ mạng mở và WPA/WPA2 cá nhân.");else edit(a.SSID,false,k==1);});
  }
  List<WifiConfiguration> saved=wifi.getConfiguredNetworks();
  if(saved!=null&&!saved.isEmpty()){
   label("Mạng đã lưu",18);
   for(WifiConfiguration c:saved)if(c.SSID!=null){
    boolean psk=c.allowedKeyManagement.get(WifiConfiguration.KeyMgmt.WPA_PSK);
    if(psk||c.allowedKeyManagement.get(WifiConfiguration.KeyMgmt.NONE))
     button(row(),plain(c.SSID),false,()->edit(plain(c.SSID),false,psk));
   }
  }
 }
 private void scan(){
  if(wifi==null||!wifi.isWifiEnabled()){list("");return;}
  String blocked=scanBlock();
  if(blocked!=null){fallbackScan(blocked);return;}
  handler.removeCallbacks(scanEnd);
  boolean started;
  try{started=wifi.startScan();}catch(SecurityException e){fallbackScan(DENIED);return;}
  catch(RuntimeException e){fallbackScan(FAILED);return;}
  if(started){status.setText("Đang tìm mạng…");handler.postDelayed(scanEnd,12000);}
  else fallbackScan(FAILED);
 }
 private void fallbackScan(String msg){
  cancel();editing=false;header(msg);options();
  button(row(),"Quét lại",true,this::scan);
 }
 private WifiConfiguration saved(){
  List<WifiConfiguration> configs;
  try{configs=wifi.getConfiguredNetworks();}catch(SecurityException denied){return null;}
  if(configs!=null)for(WifiConfiguration c:configs)
   if(name.equals(plain(c.SSID))&&c.allowedKeyManagement.get(secure?WifiConfiguration.KeyMgmt.WPA_PSK:WifiConfiguration.KeyMgmt.NONE))return c;
  return null;
 }
 private void edit(String n,boolean custom,boolean lock){
  handler.removeCallbacks(scanEnd);name=n;freshSecret=false;manual=custom;secure=lock;password=!custom&&lock;
  secretText="";editing=true;show=upper=symbols=forget=false;form();
 }
 private void refresh(){
  field.setText("Tên mạng   "+name+(manual&&!password?" ▏":""));
  if(secure&&key!=null)key.setText("Mật khẩu   "+mask(secretText,show)+(password?" ▏":""));
 }
 private void type(String c){
  if(active>=0)return;
  String s=password?secretText:name;
  if(c==null){if(!s.isEmpty())s=s.substring(0,s.offsetByCodePoints(s.length(),-1));}
  else if(password?s.length()<64:valid(s+c))s+=c;
  if(password)secretText=s;else name=s;refresh();
 }
 private void form(){
  header(secure?"WPA / WPA2 cá nhân":"Mạng mở · Không mã hóa");
  field=button(row(),"",manual&&!password,()->{if(manual){password=false;show=false;form();}});
  if(manual)button(row(),secure?"Chuyển sang mạng mở":"Dùng mật khẩu",false,()->{secure=!secure;password=secure;secretText="";show=false;form();});
  if(secure){
   key=button(row(),"",password,()->{password=true;form();});
   button(row(),show?"Ẩn mật khẩu":"Hiện mật khẩu",false,()->{show=!show;form();});
  }
  refresh();
  if(manual||secure){
   String[] rows=symbols?new String[]{"!@#$%^&*()","-_=+[]{}|\\",";:'\",.<>/?","~"+(char)96}:new String[]{"1234567890","qwertyuiop","asdfghjkl","zxcvbnm"};
   for(String line:rows){LinearLayout r=row();for(char ch:line.toCharArray()){
    String s=String.valueOf(upper?Character.toUpperCase(ch):ch);
    button(r,s,false,()->type(s));
   }}
   LinearLayout r=row();
   button(r,upper?"abc":"ABC",false,()->{symbols=false;upper=!upper;form();});
   button(r,symbols?"Chữ":"Ký hiệu",false,()->{symbols=!symbols;form();});
   button(r,"Dấu cách",false,()->type(" "));button(r,"Xóa",false,()->type(null));
  }
  LinearLayout bar=row();button(bar,"Quay lại",false,this::onBackPressed);
  button(bar,"Kết nối",true,this::connect);
  if(!manual&&saved()!=null){
   button(row(),forget?"Xác nhận quên mạng":"Quên mạng",false,()->{
    if(!forget){clearSecret();forget=true;form();return;}
    WifiConfiguration c=saved();cancel();
    if(c!=null&&wifi.removeNetwork(c.networkId))list("Đã quên mạng.");else {forget=false;form();status.setText("Không quên được mạng này.");}
   });
   if(secure&&!freshSecret)label("Để trống để dùng mật khẩu đã lưu.",14);
  }
 }
 private void connect(){
  if(active>=0)return;
  show=false;refresh();
  if(!valid(name)){status.setText("Tên mạng cần từ 1 đến 32 byte.");return;}
  if(!wifi.isWifiEnabled()){status.setText("Hãy quay lại và bật Wi-Fi trước.");return;}
  WifiConfiguration old=saved();
  if(secure&&!(old!=null&&!freshSecret&&secretText.isEmpty())&&!secret(secretText)){status.setText("Nhập 8–63 ký tự hoặc 64 chữ số hex.");return;}
  WifiInfo before=wifi.getConnectionInfo();
  boolean changing=old!=null&&!secretText.isEmpty()&&before!=null&&old.networkId==before.getNetworkId();
  int id;
  if(old!=null&&secretText.isEmpty())id=old.networkId;
  else{
   WifiConfiguration c=new WifiConfiguration();c.SSID=quote(name);c.hiddenSSID=manual;
   c.allowedKeyManagement.set(secure?WifiConfiguration.KeyMgmt.WPA_PSK:WifiConfiguration.KeyMgmt.NONE);
   if(secure)c.preSharedKey=secretText.length()==64?secretText:quote(secretText);
   try{
    if(old!=null){c.networkId=old.networkId;c.hiddenSSID=old.hiddenSSID||manual;id=wifi.updateNetwork(c);}else id=wifi.addNetwork(c);
   }finally{c.preSharedKey=null;clearSecret();}
  }
  clearSecret();
  if(id>=0&&changing){
   waitingForReauth=true;
   if(!wifi.disconnect()){fail("Không thể kết nối lại. Hãy thử lại.");return;}
  }
  if(id<0||!wifi.enableNetwork(id,true)){fail("Không thể lưu hoặc chọn mạng.");return;}
  active=id;wifi.reconnect();header("Đang nối với "+name+"…");
  button(row(),"Dừng chờ",false,this::onBackPressed);handler.postDelayed(expired,30000);check();
 }
 private void check(){
  WifiInfo i=wifi.getConnectionInfo();
  if(waitingForReauth){
   if(i==null||i.getNetworkId()!=active||i.getIpAddress()==0)waitingForReauth=false;
   return;
  }
  if(active>=0&&i!=null&&i.getNetworkId()==active&&i.getIpAddress()!=0&&(name.equals(plain(i.getSSID()))||"<unknown ssid>".equals(i.getSSID())||i.getSSID()==null)){
   cancel();list("Đã nối mạng nội bộ · "+name);
  }
 }
 private void cancel(){handler.removeCallbacks(expired);handler.removeCallbacks(scanEnd);active=-1;waitingForReauth=false;clearSecret();}
 private void fail(String msg){cancel();form();status.setText(msg);button(row(),"Thử lại",true,this::connect);}
 private final BroadcastReceiver events=new BroadcastReceiver(){
  public void onReceive(Context context,Intent intent){safe(()->{
   String a=intent.getAction();
   if(active>=0){
    if(WifiManager.SUPPLICANT_STATE_CHANGED_ACTION.equals(a)&&intent.getIntExtra(WifiManager.EXTRA_SUPPLICANT_ERROR,-1)==WifiManager.ERROR_AUTHENTICATING)
     {freshSecret=true;fail("Xác thực thất bại. Có thể sai mật khẩu.");}
    else {
     if(WifiManager.SUPPLICANT_STATE_CHANGED_ACTION.equals(a)){
      SupplicantState stage=intent.getParcelableExtra(WifiManager.EXTRA_NEW_STATE);
      if(stage==SupplicantState.DISCONNECTED||stage==SupplicantState.ASSOCIATING||stage==SupplicantState.AUTHENTICATING){
       waitingForReauth=false;return;
      }
      if(stage!=SupplicantState.COMPLETED)return;
     }
     check();
    }
   } else if(!editing){
    if(WifiManager.SCAN_RESULTS_AVAILABLE_ACTION.equals(a)){handler.removeCallbacks(scanEnd);list("");}
    else if(WifiManager.WIFI_STATE_CHANGED_ACTION.equals(a)){list("");if(wifi.isWifiEnabled()&&!scanReadBlocked)scan();}
    else if(status!=null){String blocked=scanBlock();if(blocked!=null)fallbackScan(blocked);else status.setText(current());}
   }
  });}
 };
 @Override protected void onStart(){
  super.onStart();IntentFilter f=new IntentFilter();
  f.addAction(WifiManager.SCAN_RESULTS_AVAILABLE_ACTION);f.addAction(WifiManager.NETWORK_STATE_CHANGED_ACTION);
  f.addAction(WifiManager.SUPPLICANT_STATE_CHANGED_ACTION);f.addAction(WifiManager.WIFI_STATE_CHANGED_ACTION);
  safe(()->{registerReceiver(events,f);listening=true;list("");if(wifi!=null&&wifi.isWifiEnabled()&&!scanReadBlocked&&scanBlock()==null)scan();});
 }
 @Override protected void onPause(){clearSecret();forget=false;super.onPause();}
 @Override protected void onResume(){super.onResume();ReaderCover.resume(this);if(editing&&active<0)safe(this::form);else if(!editing)safe(()->{if(wifi!=null&&wifi.isWifiEnabled()&&scanBlock()!=null)list("");});}
 @Override protected void onStop(){if(listening){unregisterReceiver(events);listening=false;}cancel();editing=false;page.removeAllViews();super.onStop();}
 @Override protected void onUserLeaveHint(){clearSecret();super.onUserLeaveHint();finish();}
 @Override public void onBackPressed(){if(editing){cancel();safe(()->list(""));}else finish();}
}
