package org.koreader.launcher;

import java.util.*;
final class BtState {
 enum Action { IDLE, ON, OFF, PAIR, CONNECT, DISCONNECT, FORGET }
 Action action=Action.IDLE;
 String target="";
 int profile=-1;
 long until;
 String message="";
 final LinkedHashSet<String> recent=new LinkedHashSet<>();
 void remember(String address){
  recent.remove(address);recent.add(address);
  if(recent.size()>5)recent.remove(recent.iterator().next());
 }
 void begin(Action what,String address,int service,long time,String label){
  action=what;target=address;profile=service;message=label;
  until=time+(what==Action.PAIR?60000:25000);
 }
 boolean busy(){return action!=Action.IDLE;}
 void end(String text){action=Action.IDLE;target="";profile=-1;message=text;}
 void check(long now,boolean on,boolean off,boolean bonded,boolean unbonded,int state){
  if(!busy())return;
  if(action==Action.ON&&on)end("Bluetooth đã bật.");
  else if(action==Action.OFF&&off)end("Bluetooth đã tắt.");
  else if(action!=Action.ON&&off)end("Bluetooth đã tắt. Hãy thử lại.");
  else if(action==Action.PAIR&&bonded){remember(target);end("Đã ghép đôi. Kiểm tra trạng thái kết nối bên dưới.");}
  else if(action==Action.FORGET&&unbonded){recent.remove(target);end("Đã quên thiết bị.");}
  else if(action==Action.CONNECT&&state==2){remember(target);end("Đã kết nối dịch vụ đã chọn.");}
  else if(action==Action.DISCONNECT&&state==0)end("Đã ngắt dịch vụ đã chọn.");
  else if(now>=until)end("Hết thời gian chờ. Kiểm tra thiết bị và thử lại.");
 }
 static String safeName(String name,String address){
  String label=name==null?"":name.replaceAll("[\\p{Cntrl}\\p{Cf}\\p{Zl}\\p{Zp}]"," ").trim();
  if(label.isEmpty())label="Thiết bị chưa đặt tên";
  if(label.codePointCount(0,label.length())>32)label=label.substring(0,label.offsetByCodePoints(0,32))+"…";
  return label+"  ·  "+address.substring(Math.max(0,address.length()-5));
 }
 static String connection(int s){
  switch(s){case 2:return "Đã kết nối";case 1:return "Đang kết nối…";case 3:return "Đang ngắt…";case 0:return "Chưa kết nối";default:return "Chưa rõ trạng thái";}
 }
}
