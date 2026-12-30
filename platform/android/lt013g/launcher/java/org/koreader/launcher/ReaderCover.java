package org.koreader.launcher;
import android.app.*;
import android.content.*;
import android.view.*;
import android.widget.*;
import android.graphics.Typeface;

/** Keep the hooks used by MainActivity and the two in-app notices. */
public final class ReaderCover extends Activity {
 public static void watch(Activity owner){ReaderTheme.directWake(owner);}
 public static void resume(Activity owner){ReaderTheme.directWake(owner);}
 public static void localOnly(Activity owner){
  owner.runOnUiThread(()->owner.startActivity(new Intent(owner,ReaderCover.class).putExtra("local",true)));
 }
 public static void storage(Activity owner){
  owner.startActivity(new Intent(owner,ReaderCover.class).putExtra("storage",true));
 }
 @Override public boolean dispatchKeyEvent(KeyEvent e){return ReaderTheme.volume(e)||super.dispatchKeyEvent(e);}
 @Override protected void onCreate(android.os.Bundle state){
  super.onCreate(state);
  ReaderTheme colors=ReaderTheme.apply(this);
  getWindow().getDecorView().setSystemUiVisibility(5894);
  boolean local=getIntent().getBooleanExtra("local",false);
  if(local||getIntent().getBooleanExtra("storage",false)){
   TextView t=new TextView(this);t.setTextColor(colors.ink);t.setBackgroundColor(colors.paper);
   t.setTextSize(20);t.setGravity(Gravity.CENTER);t.setTypeface(Typeface.SERIF);t.setPadding(50,20,50,20);
   Sputnik.title(t,local?"\n\nTính năng này cần ứng dụng ngoài.\nChạm để quay lại.":"\n\nKhông có quyền đọc và lưu sách.\nHãy dùng đường cứu hộ để kiểm tra quyền lưu trữ.\n\nChạm để kiểm tra lại.");
   t.setOnClickListener(v->{if(local||checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE)==0)finish();});
   setContentView(t);
  }else{finish();}
 }
}
