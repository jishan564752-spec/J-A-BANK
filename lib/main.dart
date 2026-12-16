import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JABankApp());
}

const navy = Color(0xFF102B50);
const gold = Color(0xFFF5D58A);
const uuid = Uuid();

class Txn {
  Txn({required this.title, required this.amount, required this.kind, required this.date, this.note = ''});
  final String title, kind, date, note;
  final double amount;
  Map<String,dynamic> toJson()=>{'title':title,'amount':amount,'kind':kind,'date':date,'note':note};
  factory Txn.fromJson(Map<String,dynamic> j)=>Txn(title:j['title'],amount:(j['amount'] as num).toDouble(),kind:j['kind'],date:j['date'],note:j['note']??'');
}
class Deposit {
  Deposit({required this.name,required this.principal,required this.rate,required this.months,required this.created});
  final String name,created; final double principal,rate; final int months;
  double get maturity=>principal*(1+rate/100*months/12);
  Map<String,dynamic> toJson()=>{'name':name,'principal':principal,'rate':rate,'months':months,'created':created};
  factory Deposit.fromJson(Map<String,dynamic> j)=>Deposit(name:j['name'],principal:(j['principal'] as num).toDouble(),rate:(j['rate'] as num).toDouble(),months:j['months'],created:j['created']);
}
class Loan {
  Loan({required this.type,required this.principal,required this.rate,required this.months,required this.created});
  final String type,created; final double principal,rate; final int months;
  double get emi {final r=rate/1200; if(r==0)return principal/months; final p=pow1(r,months); return principal*r*p/(p-1);}
  Map<String,dynamic> toJson()=>{'type':type,'principal':principal,'rate':rate,'months':months,'created':created};
  factory Loan.fromJson(Map<String,dynamic> j)=>Loan(type:j['type'],principal:(j['principal'] as num).toDouble(),rate:(j['rate'] as num).toDouble(),months:j['months'],created:j['created']);
}
double pow1(double x,int n){double v=1;for(var i=0;i<n;i++){v*=1+x;}return v;}

class BankState extends ChangeNotifier {
  double balance=50000;
  String holder='J A BANK Player';
  String account='JA${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
  String pin='1234';
  bool onlineMode=false;
  List<Txn> transactions=[];
  List<Deposit> deposits=[];
  List<Loan> loans=[];

  Future<void> load() async {
    final p=await SharedPreferences.getInstance();
    balance=p.getDouble('balance')??50000;
    holder=p.getString('holder')??holder;
    account=p.getString('account')??account;
    pin=p.getString('pin')??'1234';
    onlineMode=p.getBool('onlineMode')??false;
    final tx=p.getString('transactions');
    final fd=p.getString('deposits');
    final ln=p.getString('loans');
    if(tx!=null) transactions=(jsonDecode(tx) as List).map((e)=>Txn.fromJson(e)).toList();
    else transactions=[Txn(title:'Welcome bonus',amount:50000,kind:'credit',date:DateTime.now().toIso8601String())];
    if(fd!=null) deposits=(jsonDecode(fd) as List).map((e)=>Deposit.fromJson(e)).toList();
    if(ln!=null) loans=(jsonDecode(ln) as List).map((e)=>Loan.fromJson(e)).toList();
    notifyListeners();
  }
  Future<void> save() async {
    final p=await SharedPreferences.getInstance();
    await p.setDouble('balance',balance); await p.setString('holder',holder);
    await p.setString('account',account); await p.setString('pin',pin);
    await p.setBool('onlineMode',onlineMode);
    await p.setString('transactions',jsonEncode(transactions.map((e)=>e.toJson()).toList()));
    await p.setString('deposits',jsonEncode(deposits.map((e)=>e.toJson()).toList()));
    await p.setString('loans',jsonEncode(loans.map((e)=>e.toJson()).toList()));
  }
  Future<void> record(String title,double amount,String kind,{String note=''}) async {
    balance+=kind=='credit'?amount:-amount;
    transactions.insert(0,Txn(title:title,amount:amount,kind:kind,date:DateTime.now().toIso8601String(),note:note));
    await save(); notifyListeners();
  }
  Future<bool> createFd(String name,double amount,int months,double rate) async {
    if(amount<=0||amount>balance)return false;
    balance-=amount;
    deposits.insert(0,Deposit(name:name,principal:amount,rate:rate,months:months,created:DateTime.now().toIso8601String()));
    transactions.insert(0,Txn(title:'Fixed deposit opened',amount:amount,kind:'debit',date:DateTime.now().toIso8601String(),note:name));
    await save();notifyListeners();return true;
  }
  Future<void> closeFd(Deposit d) async {
    deposits.remove(d); final payout=d.maturity;
    balance+=payout;
    transactions.insert(0,Txn(title:'FD maturity credited',amount:payout,kind:'credit',date:DateTime.now().toIso8601String(),note:d.name));
    await save();notifyListeners();
  }
  Future<void> applyLoan(String type,double amount,int months,double rate) async {
    loans.insert(0,Loan(type:type,principal:amount,rate:rate,months:months,created:DateTime.now().toIso8601String()));
    balance+=amount;
    transactions.insert(0,Txn(title:'Demo $type loan credited',amount:amount,kind:'credit',date:DateTime.now().toIso8601String(),note:'Simulated loan'));
    await save();notifyListeners();
  }
}

class JABankApp extends StatefulWidget { const JABankApp({super.key}); @override State<JABankApp> createState()=>_JABankAppState(); }
class _JABankAppState extends State<JABankApp>{
  final state=BankState(); bool ready=false;
  @override void initState(){super.initState();state.load().then((_){if(mounted)setState(()=>ready=true);});}
  @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,title:'J A BANK',theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:navy),scaffoldBackgroundColor:const Color(0xFFF4F6FA),useMaterial3:true),home:ready?BankHome(state:state):const Scaffold(body:Center(child:CircularProgressIndicator())));
}
class BankHome extends StatefulWidget{const BankHome({super.key,required this.state});final BankState state;@override State<BankHome> createState()=>_BankHomeState();}
class _BankHomeState extends State<BankHome>{
  int tab=0; BankState get s=>widget.state;
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:s,builder:(context,_){
    final pages=[Dashboard(s,onTab:(i)=>setState(()=>tab=i)),Services(s),TransferPage(s),HistoryPage(s),ProfilePage(s)];
    return Scaffold(
      appBar:AppBar(backgroundColor:navy,foregroundColor:Colors.white,title:const Row(children:[Icon(Icons.account_balance,color:gold),SizedBox(width:9),Text('J A BANK',style:TextStyle(fontWeight:FontWeight.bold,letterSpacing:1.1))]),actions:[Padding(padding:const EdgeInsets.only(right:14),child:Center(child:Text(s.onlineMode?'ONLINE DEMO':'OFFLINE',style:const TextStyle(color:gold,fontWeight:FontWeight.bold))))]),
      body:pages[tab],
      bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(i)=>setState(()=>tab=i),destinations:const[
        NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Home'),
        NavigationDestination(icon:Icon(Icons.grid_view),label:'Services'),
        NavigationDestination(icon:Icon(Icons.swap_horiz),label:'Transfer'),
        NavigationDestination(icon:Icon(Icons.receipt_long),label:'Passbook'),
        NavigationDestination(icon:Icon(Icons.person_outline),label:'Profile'),
      ]),
    );
  });
}

class Dashboard extends StatelessWidget{
  const Dashboard(this.s,{super.key,required this.onTab});final BankState s;final ValueChanged<int> onTab;
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(17),children:[
    Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[navy,Color(0xFF24558B)]),borderRadius:BorderRadius.circular(22)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('TOTAL VIRTUAL BALANCE',style:TextStyle(color:Colors.white70,letterSpacing:1)),const SizedBox(height:8),
      Text('₹ ${s.balance.toStringAsFixed(2)}',style:const TextStyle(color:Colors.white,fontSize:31,fontWeight:FontWeight.bold)),
      const SizedBox(height:18),Text('A/C  ${s.account}',style:const TextStyle(color:Colors.white70)),Text(s.holder,style:const TextStyle(color:gold,fontWeight:FontWeight.w600)),
    ])),
    const SizedBox(height:17),
    Row(children:[Expanded(child:QuickAction('Deposit',Icons.add_circle,()=>amountDialog(context,s,'Deposit',true))),const SizedBox(width:9),Expanded(child:QuickAction('Withdraw',Icons.remove_circle,()=>atmDialog(context,s)))]),
    const SizedBox(height:9),
    Row(children:[Expanded(child:QuickAction('Transfer',Icons.send,()=>onTab(2))),const SizedBox(width:9),Expanded(child:QuickAction('Services',Icons.grid_view,()=>onTab(1)))]),
    const SizedBox(height:20),const Text('Recent activity',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
    ...s.transactions.take(4).map((t)=>TxnTile(t)),
    const Padding(padding:EdgeInsets.only(top:10),child:Text('J A BANK is a fictional banking simulator. All money is virtual.',style:TextStyle(color:Colors.black54,fontSize:12))),
  ]);
}
class QuickAction extends StatelessWidget{
  const QuickAction(this.label,this.icon,this.onTap,{super.key});final String label;final IconData icon;final VoidCallback onTap;
  @override Widget build(BuildContext context)=>Card(child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(13),child:Padding(padding:const EdgeInsets.symmetric(vertical:16),child:Column(children:[Icon(icon,color:navy,size:27),const SizedBox(height:5),Text(label,style:const TextStyle(fontWeight:FontWeight.w600))]))));
}

Future<double?> askAmount(BuildContext context,String title,{String label='Amount (virtual ₹)'})async{
  final c=TextEditingController();
  return showDialog<double>(context:context,builder:(ctx)=>AlertDialog(title:Text(title),content:TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:label,prefixText:'₹ ')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,double.tryParse(c.text)),child:const Text('Continue'))]));
}
Future<void> amountDialog(BuildContext context,BankState s,String title,bool credit)async{
  final amount=await askAmount(context,title);if(amount==null||amount<=0)return;
  if(!credit&&amount>s.balance){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Insufficient virtual balance')));return;}
  await s.record(title,amount,credit?'credit':'debit');
}
Future<void> atmDialog(BuildContext context,BankState s)async{
  final pinCtrl=TextEditingController();
  final entered=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('ATM verification'),content:TextField(controller:pinCtrl,obscureText:true,maxLength:4,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Enter demo ATM PIN')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,pinCtrl.text),child:const Text('Verify'))]));
  if(entered==null)return;
  if(entered!=s.pin){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Incorrect demo PIN')));return;}
  await amountDialog(context,s,'ATM cash withdrawal',false);
}

class Services extends StatelessWidget{
  const Services(this.s,{super.key});final BankState s;
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(17),children:[
    const Text('Banking services',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    Card(child:ListTile(leading:const Icon(Icons.account_balance_wallet,color:navy),title:const Text('Account details'),subtitle:Text('${s.holder} • ${s.account}'),)),
    Card(child:ListTile(leading:const Icon(Icons.savings,color:navy),title:const Text('Fixed Deposit (FD)'),subtitle:Text('${s.deposits.length} active demo deposits'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>FdPage(s))))),
    Card(child:ListTile(leading:const Icon(Icons.request_quote,color:navy),title:const Text('Loans & EMI calculator'),subtitle:Text('${s.loans.length} demo loan applications'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>LoanPage(s))))),
    Card(child:ListTile(leading:const Icon(Icons.credit_card,color:navy),title:const Text('Virtual debit card'),subtitle:const Text('Demo only • Not valid for purchases'))),
    Card(child:ListTile(leading:const Icon(Icons.receipt_long,color:navy),title:const Text('Cheque book'),subtitle:const Text('Coming in a later version'))),
    Card(child:ListTile(leading:const Icon(Icons.lock_outline,color:navy),title:const Text('ATM PIN'),subtitle:const Text('Change your demo PIN in Profile'))),
  ]);
}
class FdPage extends StatelessWidget{
  const FdPage(this.s,{super.key});final BankState s;
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Fixed Deposits')),body:AnimatedBuilder(animation:s,builder:(_,__)=>ListView(padding:const EdgeInsets.all(16),children:[
    FilledButton.icon(onPressed:()=>openFd(context,s),icon:const Icon(Icons.add),label:const Text('Open new FD')),
    const SizedBox(height:10),if(s.deposits.isEmpty)const Text('No fixed deposits yet.'),
    ...s.deposits.map((d)=>Card(child:ListTile(title:Text(d.name),subtitle:Text('Principal ₹${d.principal.toStringAsFixed(2)} • ${d.months} months • ${d.rate}% p.a.'),trailing:Text('₹${d.maturity.toStringAsFixed(2)}',style:const TextStyle(fontWeight:FontWeight.bold)),onTap:()=>showDialog(context:context,builder:(ctx)=>AlertDialog(title:Text(d.name),content:Text('Estimated maturity value: ₹${d.maturity.toStringAsFixed(2)}\\nThis is a simplified demo calculation.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),FilledButton(onPressed:()async{Navigator.pop(ctx);await s.closeFd(d);},child:const Text('Close FD & credit'))]))))),
  ])));
}
Future<void> openFd(BuildContext context,BankState s)async{
  final name=TextEditingController(text:'My Fixed Deposit');final amount=TextEditingController();final months=TextEditingController(text:'12');
  final data=await showDialog<List<String>>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Open demo FD'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:name,decoration:const InputDecoration(labelText:'Deposit name')),TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Principal amount')),TextField(controller:months,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Duration in months'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,[name.text,amount.text,months.text]),child:const Text('Create'))]));
  if(data==null)return;final a=double.tryParse(data[1])??0;final m=int.tryParse(data[2])??0;
  if(a<=0||m<=0||a>s.balance){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter a valid amount and duration within your balance')));return;}
  await s.createFd(data[0],a,m,6.5);
}
class LoanPage extends StatefulWidget{const LoanPage(this.s,{super.key});final BankState s;@override State<LoanPage> createState()=>_LoanPageState();}
class _LoanPageState extends State<LoanPage>{
  String type='Personal';final amount=TextEditingController(text:'10000');int months=12;double rate=12;
  double get principal=>double.tryParse(amount.text)??0;
  double get emi{final r=rate/1200;if(months<=0||principal<=0)return 0;final f=pow1(r,months);return principal*r*f/(f-1);}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Loans & EMI')),body:AnimatedBuilder(animation:widget.s,builder:(_,__)=>ListView(padding:const EdgeInsets.all(17),children:[
    const Text('Loan simulator',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold)),
    const Text('Demo loan approval is automatic. No real credit check or money is involved.'),
    const SizedBox(height:12),DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Loan type'),items:['Personal','Home','Car','Education'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>type=v??'Personal')),
    TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Loan amount (virtual ₹)'),onChanged:(_)=>setState((){})),
    const SizedBox(height:10),Text('Duration: $months months'),Slider(value:months.toDouble(),min:6,max:60,divisions:9,label:'$months months',onChanged:(v)=>setState(()=>months=v.round())),
    Text('Demo interest rate: ${rate.toStringAsFixed(1)}% p.a.'),
    Card(child:ListTile(title:const Text('Estimated monthly EMI'),subtitle:Text('₹ ${emi.toStringAsFixed(2)}',style:const TextStyle(fontSize:25,fontWeight:FontWeight.bold,color:navy)))),
    FilledButton(onPressed:principal<=0?null:()async{await widget.s.applyLoan(type,principal,months,rate);if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Demo loan credited to virtual balance')));},child:const Text('Apply for demo loan')),
    const SizedBox(height:20),const Text('Your demo loans',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
    ...widget.s.loans.map((l)=>Card(child:ListTile(title:Text('${l.type} loan'),subtitle:Text('₹${l.principal.toStringAsFixed(0)} • ${l.months} months • ${l.rate}%'),trailing:Text('EMI\\n₹${l.emi.toStringAsFixed(0)}',textAlign:TextAlign.end)))),
  ])));
  }
}
class TransferPage extends StatelessWidget{
  const TransferPage(this.s,{super.key});final BankState s;
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Virtual money transfer',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    const SizedBox(height:8),const Text('This starter does not yet connect to other player accounts. A transfer request is recorded as a simulated debit only. Online multiplayer transfers require a secure backend.'),
    const SizedBox(height:16),FilledButton.icon(onPressed:()=>transfer(context,s),icon:const Icon(Icons.send),label:const Text('Record demo transfer')),
  ]));
}
Future<void> transfer(BuildContext context,BankState s)async{
  final recipient=TextEditingController();final amount=TextEditingController();
  final data=await showDialog<List<String>>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Demo transfer'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:recipient,decoration:const InputDecoration(labelText:'Recipient / reference')),TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Amount'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,[recipient.text,amount.text]),child:const Text('Continue'))]));
  if(data==null)return;final a=double.tryParse(data[1])??0;
  if(data[0].trim().isEmpty||a<=0||a>s.balance){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Check recipient and amount')));return;}
  await s.record('Demo transfer to ${data[0]}',a,'debit',note:'Not delivered to another account');
  if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Demo debit recorded. No recipient was credited.')));
}
class HistoryPage extends StatelessWidget{const HistoryPage(this.s,{super.key});final BankState s;
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(17),children:[const Text('Passbook & transaction history',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold)),const SizedBox(height:10),if(s.transactions.isEmpty)const Text('No transactions yet.'),...s.transactions.map((t)=>TxnTile(t))]);
}
class TxnTile extends StatelessWidget{const TxnTile(this.t,{super.key});final Txn t;
  @override Widget build(BuildContext context){final credit=t.kind=='credit';final d=DateTime.tryParse(t.date);return Card(child:ListTile(leading:CircleAvatar(backgroundColor:credit?Colors.green.shade50:Colors.red.shade50,child:Icon(credit?Icons.south_west:Icons.north_east,color:credit?Colors.green:Colors.red)),title:Text(t.title),subtitle:Text('${d?.toLocal().toString().substring(0,16)??t.date}${t.note.isEmpty?'':' • ${t.note}'}'),trailing:Text('${credit?'+':'-'}₹${t.amount.toStringAsFixed(2)}',style:TextStyle(fontWeight:FontWeight.bold,color:credit?Colors.green:Colors.red))));}
}
class ProfilePage extends StatelessWidget{const ProfilePage(this.s,{super.key});final BankState s;
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(17),children:[
    const Text('Profile & settings',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text(s.holder),subtitle:Text(s.account))),
    Card(child:SwitchListTile(title:const Text('Online mode'),subtitle:const Text('Demo preference only; server connection not configured'),value:s.onlineMode,onChanged:(v)async{s.onlineMode=v;await s.save();s.notifyListeners();})),
    Card(child:ListTile(leading:const Icon(Icons.edit),title:const Text('Change display name'),onTap:()=>rename(context,s))),
    Card(child:ListTile(leading:const Icon(Icons.password),title:const Text('Change demo ATM PIN'),onTap:()=>changePin(context,s))),
    const Padding(padding:EdgeInsets.all(10),child:Text('This app stores simulator data locally. Do not enter real bank details, passwords or PINs.',style:TextStyle(color:Colors.black54))),
  ]);
}
Future<void> rename(BuildContext context,BankState s)async{final c=TextEditingController(text:s.holder);final v=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Display name'),content:TextField(controller:c),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text.trim()),child:const Text('Save'))]));if(v!=null&&v.isNotEmpty){s.holder=v;await s.save();s.notifyListeners();}}
Future<void> changePin(BuildContext context,BankState s)async{final c=TextEditingController();final v=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('New 4-digit demo PIN'),content:TextField(controller:c,maxLength:4,keyboardType:TextInputType.number,obscureText:true),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text),child:const Text('Save'))]));if(v!=null&&RegExp(r'^\d{4}$').hasMatch(v)){s.pin=v;await s.save();s.notifyListeners();}}
