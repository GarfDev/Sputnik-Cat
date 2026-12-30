package com.android.settings.bluetooth;

import android.app.Activity;
import android.content.res.Configuration;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.text.Editable;
import android.view.*;
import android.widget.*;

/**
 * Source overlay for the trusted Settings activity only. Keep its real pairing
 * challenge, filters, warnings, controller, buttons and cancellation lifecycle.
 * No Bluetooth API access and no secondary receiver.
 */
public final class GarfPairingSkin {
 private final Activity owner;
 private final int paper,ink,accent,keys;
 private boolean letters,shift,symbols;
 private EditText field;
 private LinearLayout keyboard;
 private GarfPairingSkin(Activity a){
  owner=a;
  boolean night=(a.getResources().getConfiguration().uiMode&Configuration.UI_MODE_NIGHT_MASK)==Configuration.UI_MODE_NIGHT_YES;
  paper=night?0xff000000:0xffffffff;
  ink=night?0xfff5f5f5:0xff222222;
  accent=night?0xffbfd698:0xff465b29;
  keys=night?0xff252525:0xffefefef;
 }
 private int dp(int n){return Math.round(n*owner.getResources().getDisplayMetrics().density);}
 private void style(View v){
  if(v.getVisibility()!=View.VISIBLE)return;
  if(v instanceof EditText){
   field=(EditText)v;
   field.setSaveEnabled(false);
   field.setShowSoftInputOnFocus(false);
   field.setLongClickable(false);
   field.setTextColor(ink);
   field.setHintTextColor(accent);
  }else if(v instanceof TextView){
   TextView t=(TextView)v;
   if(!(v instanceof Button))t.setTextColor(ink);
   else if(v.getId()==android.R.id.button1||v.getId()==android.R.id.button2){
    // Keep the real enabled state and the system-provided wording.
    t.setTextColor(new android.content.res.ColorStateList(
     new int[][]{new int[]{android.R.attr.state_enabled},new int[]{}},new int[]{accent,0xff808080}));
    t.setFilterTouchesWhenObscured(true);
   }
  }
  if(v instanceof ViewGroup){
   ViewGroup g=(ViewGroup)v;
   for(int i=0;i<g.getChildCount();i++)style(g.getChildAt(i));
  }
 }
 private void key(LinearLayout row,String label,Runnable action){
  TextView t=new TextView(owner);
  t.setGravity(Gravity.CENTER);t.setText(label);t.setTextSize(17);t.setTextColor(ink);
  t.setFilterTouchesWhenObscured(true);
  GradientDrawable bg=new GradientDrawable();bg.setColor(keys);bg.setCornerRadius(dp(8));t.setBackground(bg);
  t.setOnClickListener(v->{if(field.isEnabled()&&field.isShown())action.run();});
  LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,dp(44),1);lp.setMargins(dp(2),dp(2),dp(2),dp(2));row.addView(t,lp);
 }
 private void input(String glyph){
  Editable value=field.getText();
  int i=field.getSelectionStart(),j=field.getSelectionEnd();
  if(i<0||j<0)i=j=value.length();
  int lo=Math.min(i,j),hi=Math.max(i,j);
  if(glyph.isEmpty()&&lo==hi&&lo>0)lo--;
  value.replace(lo,hi,glyph);
  field.setSelection(Math.min(value.length(),lo+glyph.length()));
 }
 private LinearLayout row(){
  LinearLayout row=new LinearLayout(owner);keyboard.addView(row,-1,-2);return row;
 }
 private void keys(){
  keyboard.removeAllViews();
  String[] rows=!letters?new String[]{"123","456","789","0"}:
   symbols?new String[]{"!@#$%^&*()","-_=+[]{}|\\",";:'\",.<>/?","~"+(char)96}:
   new String[]{"qwertyuiop","asdfghjkl","zxcvbnm"};
  for(String line:rows){
   LinearLayout r=row();
   for(char c:line.toCharArray()){
    String glyph=String.valueOf(shift?Character.toUpperCase(c):c);
    key(r,glyph,()->input(glyph));
   }
  }
  LinearLayout bar=row();
  key(bar,letters?"123":"ABC",()->{letters=!letters;symbols=false;keys();});
  if(letters){
   key(bar,shift?"abc":"ABC",()->{shift=!shift;symbols=false;keys();});
   key(bar,symbols?"Chữ":"#+=",()->{symbols=!symbols;keys();});
   key(bar,"Cách",()->input(" "));
  }
  key(bar,"Xóa",()->input(""));
 }
 private void apply(){
  Window w=owner.getWindow();
  if(w==null||owner.isFinishing())return;
  w.addFlags(WindowManager.LayoutParams.FLAG_SECURE);
  View content=owner.findViewById(android.R.id.content);
  if(!(content instanceof ViewGroup))return;
  ViewGroup host=(ViewGroup)content;
  if(host.getChildCount()!=1)return;
  View original=host.getChildAt(0);
  LinearLayout wrapper=new LinearLayout(owner);wrapper.setOrientation(LinearLayout.VERTICAL);
  wrapper.setBackgroundColor(paper);
  TextView title=new TextView(owner);title.setTypeface(Typeface.SERIF);title.setTextSize(19);title.setTextColor(accent);
  title.setPadding(dp(14),dp(12),dp(14),dp(8));
  title.setText("GarfReader  /  Ghép đôi Bluetooth\nChỉ đồng ý nếu bạn nhận ra thiết bị. Đối chiếu mã nếu có.");
  wrapper.addView(title,-1,-2);
  style(original);
  host.removeView(original);
  wrapper.addView(original,new LinearLayout.LayoutParams(-1,0,1));
  if(field!=null){
   w.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_HIDDEN);
   keyboard=new LinearLayout(owner);keyboard.setOrientation(LinearLayout.VERTICAL);
   keyboard.setPadding(dp(8),0,dp(8),dp(10));
   wrapper.addView(keyboard,-1,-2);keys();
  }
  host.addView(wrapper,-1,-1);
  w.setLayout(-1,-1);
  w.getDecorView().setSystemUiVisibility(5894);
 }
 public static void attach(Activity owner){new GarfPairingSkin(owner).apply();}
}
