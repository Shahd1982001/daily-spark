import 'package:daily_spark/data/local/habit_store.dart';
import 'package:daily_spark/design_system/theme/spark_palette.dart';
import 'package:daily_spark/l10n/strings.dart';
import 'package:daily_spark/state/habit_providers.dart';
import 'package:daily_spark/screens/home/home_screen.dart';
import 'package:daily_spark/screens/habits/habits_screen.dart';
import 'package:daily_spark/screens/progress/progress_screen.dart';
import 'package:daily_spark/screens/profile/profile_screen.dart';
import 'package:daily_spark/screens/add_habit/add_habit_screen.dart';
import 'package:daily_spark/screens/habit_details/habit_details_screen.dart';
import 'package:daily_spark/screens/welcome/welcome_screen.dart';
import 'package:daily_spark/screens/login/login_screen.dart';
import 'package:daily_spark/screens/sign_up/sign_up_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
void main() {
 TestWidgetsFlutterBinding.ensureInitialized();
 setUpAll(() async {
  final font=FontLoader('PlusJakartaSans');
  for(final w in ['400','500','600','700','800']) {font.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$w.ttf'));} await font.load();
  final ar=FontLoader('IBMPlexSansArabic'); for(final w in ['Regular','Medium','SemiBold','Bold']) {ar.addFont(rootBundle.load('assets/fonts/ibm_plex_arabic/IBMPlexSansArabic-$w.ttf'));} await ar.load();
 });
 final screens=<String,Widget Function()>{'home':()=>const HomeScreen(),'habits':()=>const HabitsScreen(),'progress':()=>const ProgressScreen(),'profile':()=>const ProfileScreen(),'add':()=>const AddHabitScreen(),'details':()=>const HabitDetailsScreen(),'welcome':()=>const WelcomeScreen(),'login':()=>const LoginScreen(),'signup':()=>const SignUpScreen()};
 final sizes=<String,Size>{'small':const Size(320,568),'phone':const Size(390,844),'tablet':const Size(768,1024),'desktop':const Size(1440,900),'landscape':const Size(1024,600)};
 for(final locale in ['en','ar','de','zh','fr','es','ru']) {for(final entry in sizes.entries) {for(final screen in screens.entries) {
 testWidgets('$locale ${entry.key} ${screen.key}',(tester) async {
  final previous=FlutterError.onError; FlutterError.onError=(details){ FlutterError.dumpErrorToConsole(details, forceReport:true); previous?.call(details); }; addTearDown(()=>FlutterError.onError=previous);
  SharedPreferences.setMockInitialValues({}); Strings.locale=Locale(locale); addTearDown(()=>Strings.locale=const Locale('en'));
  tester.view.physicalSize=entry.value;tester.view.devicePixelRatio=1;addTearDown(tester.view.reset);
  final c=ProviderContainer(overrides:[habitStoreProvider.overrideWithValue(MemoryHabitStore())]);addTearDown(c.dispose);await c.read(habitsProvider.future);
  await tester.pumpWidget(UncontrolledProviderScope(container:c,child:SparkThemeScope(palette:SparkPalette.light,child:MaterialApp(locale:Locale(locale),supportedLocales:Strings.supportedLocales,localizationsDelegates:const [GlobalMaterialLocalizations.delegate,GlobalWidgetsLocalizations.delegate,GlobalCupertinoLocalizations.delegate],builder:(context,child)=>LayoutBuilder(builder:(context,box){final width=box.maxWidth.clamp(0.0,480.0); return Center(child:SizedBox(width:width,height:box.maxHeight,child:MediaQuery(data:MediaQuery.of(context).copyWith(size:Size(width,box.maxHeight)),child:child!)));}),home:screen.value()))));
  await tester.pump(const Duration(milliseconds:100)); expect(tester.takeException(),isNull);await tester.pumpWidget(const SizedBox());
 });
 }}}
}
