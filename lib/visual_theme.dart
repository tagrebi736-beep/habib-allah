import 'package:flutter/material.dart';

const kIslamicGreen = Color(0xFF063F2D);
const kIslamicDeep = Color(0xFF022D20);
const kIslamicGold = Color(0xFFE2C36A);
const kIslamicCream = Color(0xFFFFF4D1);

class IslamicPageHeader extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final double height;
  const IslamicPageHeader({super.key, required this.title, this.subtitle='رفيقك في طريق الإيمان', this.icon=Icons.mosque_rounded, this.height=190});
  @override Widget build(BuildContext context) => Container(
    height: height, margin: const EdgeInsets.fromLTRB(12,10,12,14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topRight,end: Alignment.bottomLeft,colors:[Color(0xFF07563B),kIslamicDeep,Color(0xFF012719)]),
      borderRadius: BorderRadius.circular(28), border: Border.all(color:kIslamicGold,width:1.5),
      boxShadow: const [BoxShadow(color:Color(0x33000000),blurRadius:14,offset:Offset(0,7))]),
    child: Stack(children:[
      Positioned(left:-22,bottom:-42,child:Icon(Icons.mosque_rounded,size:180,color:Colors.white.withOpacity(.045))),
      Positioned(right:18,top:16,child:Icon(Icons.nights_stay_rounded,color:kIslamicGold.withOpacity(.8),size:26)),
      Padding(padding:const EdgeInsets.symmetric(horizontal:22,vertical:20),child:Row(children:[
        Container(width:76,height:76,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:kIslamicGold,width:2),color:Colors.white.withOpacity(.06)),child:Icon(icon,color:kIslamicGold,size:40)),
        const SizedBox(width:18),Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[
          Text(title,textAlign:TextAlign.right,style:const TextStyle(color:kIslamicCream,fontSize:25,fontWeight:FontWeight.bold)),
          const SizedBox(height:7),Text(subtitle,textAlign:TextAlign.right,style:TextStyle(color:kIslamicCream.withOpacity(.82),fontSize:14)),
          const SizedBox(height:12),Container(width:118,height:2,color:kIslamicGold),
        ]))
      ]))
    ]));
}
