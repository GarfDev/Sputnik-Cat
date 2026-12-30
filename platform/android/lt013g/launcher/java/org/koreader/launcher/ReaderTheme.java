package org.koreader.launcher;
import android.app.Activity;
import android.view.KeyEvent;
import android.view.WindowManager;

public final class ReaderTheme {
 private static final java.util.concurrent.atomic.AtomicBoolean pendingHome=new java.util.concurrent.atomic.AtomicBoolean();
 public static void intent(android.content.Intent i){
  pendingHome.set(i!=null&&android.content.Intent.ACTION_MAIN.equals(i.getAction())&&i.hasCategory(android.content.Intent.CATEGORY_HOME));
 }
 public static boolean home(){return pendingHome.getAndSet(false);}
 static volatile boolean dark;
 final int ink, paper, olive, soft;
 ReaderTheme(boolean night) {
  ink=night?0xfff5f5f5:0xff222222;
  paper=night?0xff000000:0xffffffff;
  olive=night?0xffbfd698:0xff465b29;
  soft=night?0xff252525:0xffefefef;
 }
 public static void sync(Activity a,int night) {
  dark=night!=0;
  a.runOnUiThread(()->apply(a));
 }
 // Android 7.1.2. Only dismiss a swipe screen while a reader window is active.
 static void directWake(Activity a) {
  android.app.KeyguardManager keyguard=(android.app.KeyguardManager)a.getSystemService(android.content.Context.KEYGUARD_SERVICE);
  int flag=WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD;
  if(keyguard!=null&&!keyguard.isKeyguardSecure()) a.getWindow().addFlags(flag);
  else a.getWindow().clearFlags(flag);
 }
 static ReaderTheme apply(Activity a) {
  directWake(a);
  // Only a palette hint. No network names or reading data in the window title.
  a.getWindow().setTitle(dark?"Sputnik Cat.Night":"Sputnik Cat");
  a.getWindow().setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_HIDDEN);
  return new ReaderTheme(dark);
 }
 static boolean volume(KeyEvent e) {
  int k=e.getKeyCode();
  return k==KeyEvent.KEYCODE_VOLUME_UP||k==KeyEvent.KEYCODE_VOLUME_DOWN||k==KeyEvent.KEYCODE_VOLUME_MUTE;
 }
}
