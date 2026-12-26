import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:rysolve/auth/guest_manager.dart';
import 'package:rysolve/goals/goals_manager.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:rysolve/constants.dart';
import 'package:rysolve/habits/habits_manager.dart';
import 'package:rysolve/navigation/app_state_manager.dart';
import 'package:rysolve/navigation/routes.dart';
import 'package:rysolve/settings/color_icon.dart';
import 'package:rysolve/settings/settings_manager.dart';
import 'package:rysolve/subscription/weekly_report_email_tile.dart';
import 'package:loader_overlay/loader_overlay.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends StatefulWidget {
  static MaterialPage page() {
    return MaterialPage(
      name: Routes.settingsPath,
      key: ValueKey(Routes.settingsPath),
      child: const SettingsScreen(),
    );
  }

  const SettingsScreen({
    Key? key,
  }) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  PackageInfo _packageInfo = PackageInfo(
    appName: 'Rysolve',
    packageName: 'Rysolve',
    version: '1.0.0',
    buildNumber: 'Unknown',
    buildSignature: 'Unknown',
  );

  Future<void> testTime(context) async {
    TimeOfDay? selectedTime;
    TimeOfDay initialTime =
        Provider.of<SettingsManager>(context, listen: false).getDailyNot;
    selectedTime = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (selectedTime != null) {
      Provider.of<SettingsManager>(context, listen: false).setDailyNot =
          selectedTime;
    }
  }

  @override
  void initState() {
    super.initState();
    _initPackageInfo();
  }

  Future<void> _initPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    setState(() {
      _packageInfo = info;
    });
  }

  Future<void> _deleteAccount() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return;
    final passwordController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete your account?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('This permanently deletes your Rysolve account and its cloud data. Your guest data and device settings will be kept. Active subscriptions must be cancelled separately in the Apple App Store or Google Play.'),
          const SizedBox(height: 16),
          TextField(controller: passwordController, obscureText: true, autofocus: true, decoration: const InputDecoration(labelText: 'Confirm your password')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Continue')),
        ],
      ),
    );
    if (confirmed != true || !mounted) { passwordController.dispose(); return; }
    final password = passwordController.text;
    passwordController.dispose();
    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter your password to continue.')));
      return;
    }
    final habits = Provider.of<HabitsManager>(context, listen: false);
    final guest = Provider.of<GuestManager>(context, listen: false);
    final goals = Provider.of<GoalsManager>(context, listen: false);
    final guestId = guest.guestId;
    if (guestId == null || guestId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Guest storage could not be prepared. Please try again.')));
      return;
    }
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email!, password: password));
      habits.removeNotifications(habits.allHabits);
      // Server function recursively removes all Firestore subcollections and Firebase Auth.
      await FirebaseFunctions.instanceFor(region: 'europe-west2').httpsCallable('deleteRysolveAccount').call();
      // Remove only this account's local rows; guest rows and device settings remain.
      await habits.database.deleteAllDataForOwner(user.uid);
      await FirebaseAuth.instance.signOut();
      await guest.continueAsGuest();
      await habits.switchOwner(guestId);
      await goals.loadGoals();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your account has been deleted. You are now using Rysolve as a guest.')));
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final message = error.code == 'wrong-password' || error.code == 'invalid-credential'
          ? 'The password is incorrect. Please try again.'
          : error.code == 'requires-recent-login'
              ? 'Please sign in again before deleting your account.'
              : 'Account deletion could not be completed: ${error.message ?? error.code}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Server deletion failed: ${error.message ?? error.code}. Your account may still exist; contact support if this persists.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Deletion could not be completed: $error')));
    }
  }

  showRestoreDialog(BuildContext context) {
    AwesomeDialog(
      context: context,
      dialogType: DialogType.warning,
      headerAnimationLoop: false,
      animType: AnimType.bottomSlide,
      title: "Warning",
      desc: "All habits will be replaced with habits from backup.",
      btnOkText: "Restore",
      btnCancelText: "Cancel",
      btnCancelColor: Colors.grey,
      btnOkColor: HabitColors.primary,
      btnCancelOnPress: () {},
      btnOkOnPress: () async {
        await Provider.of<HabitsManager>(context, listen: false).loadBackup();
      },
    ).show();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppStateManager>(
      builder: (
        context,
        appStateManager,
        child,
      ) {
        return LoaderOverlay(
          useDefaultLoading: false,
          child: Scaffold(
            appBar: AppBar(
              title: const Text(
                'Settings',
              ),
              backgroundColor: Colors.transparent,
              iconTheme: Theme.of(context).iconTheme,
            ),
            body: SingleChildScrollView(
              child: Center(
                child: Column(
                  children: <Widget>[
                    ListTile(
                      title: const Text("Theme"),
                      trailing: DropdownButton<String>(
                        items: Provider.of<SettingsManager>(context)
                            .getThemeList
                            .map((String value) {
                          return DropdownMenuItem<String>(
                            value: value,
                            child: Text(
                              value,
                              textAlign: TextAlign.center,
                            ),
                          );
                        }).toList(),
                        value: Provider.of<SettingsManager>(context)
                            .getThemeString,
                        onChanged: (value) {
                          Provider.of<SettingsManager>(context, listen: false)
                              .setTheme = value!;
                        },
                      ),
                    ),
                    ListTile(
                      title: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Text("First day of the week"),
                          SizedBox(width: 5),
                        ],
                      ),
                      trailing: DropdownButton<String>(
                        alignment: Alignment.center,
                        items: Provider.of<SettingsManager>(context)
                            .getWeekStartList
                            .map((String value) {
                          return DropdownMenuItem<String>(
                            alignment: Alignment.center,
                            value: value,
                            child: Text(
                              value,
                              textAlign: TextAlign.center,
                            ),
                          );
                        }).toList(),
                        value:
                            Provider.of<SettingsManager>(context).getWeekStart,
                        onChanged: (value) {
                          Provider.of<SettingsManager>(context, listen: false)
                              .setWeekStart = value!;
                        },
                      ),
                    ),
                    ListTile(
                      title: const Text("Notifications"),
                      trailing: Switch(
                        value: Provider.of<SettingsManager>(context)
                            .getShowDailyNot,
                        onChanged: (value) async {
                          Provider.of<SettingsManager>(context, listen: false)
                              .setShowDailyNot = value;
                        },
                      ),
                    ),
                    ListTile(
                      enabled:
                          Provider.of<SettingsManager>(context).getShowDailyNot,
                      title: const Text("Notification time"),
                      trailing: InkWell(
                        onTap: () {
                          if (Provider.of<SettingsManager>(context,
                                  listen: false)
                              .getShowDailyNot) {
                            testTime(context);
                          }
                        },
                        child: Text(
                          "${Provider.of<SettingsManager>(context).getDailyNot.hour.toString().padLeft(2, '0')}"
                          ":"
                          "${Provider.of<SettingsManager>(context).getDailyNot.minute.toString().padLeft(2, '0')}",
                          style: TextStyle(
                              color: (Provider.of<SettingsManager>(context)
                                      .getShowDailyNot)
                                  ? null
                                  : Theme.of(context).disabledColor),
                        ),
                      ),
                    ),
                    const WeeklyReportEmailTile(),
                    ListTile(
                      title: const Text("Sound effects"),
                      trailing: Switch(
                        value: Provider.of<SettingsManager>(context)
                            .getSoundEffects,
                        onChanged: (value) {
                          Provider.of<SettingsManager>(context, listen: false)
                              .setSoundEffects = value;
                        },
                      ),
                    ),
                    ListTile(
                      title: const Text("Show month name"),
                      trailing: Switch(
                        value: Provider.of<SettingsManager>(context)
                            .getShowMonthName,
                        onChanged: (value) {
                          Provider.of<SettingsManager>(context, listen: false)
                              .setShowMonthName = value;
                        },
                      ),
                    ),
                    ListTile(
                      title: const Text("Set colors"),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ColorIcon(
                            color: Provider.of<SettingsManager>(context,
                                    listen: false)
                                .checkColor,
                            icon: Icons.check,
                            defaultColor: HabitColors.primary,
                            onPicked: (value) {
                              Provider.of<SettingsManager>(context,
                                      listen: false)
                                  .checkColor = value;
                            },
                          ),
                          ColorIcon(
                            color: Provider.of<SettingsManager>(context,
                                    listen: false)
                                .failColor,
                            icon: Icons.close,
                            defaultColor: HabitColors.red,
                            onPicked: (value) {
                              Provider.of<SettingsManager>(context,
                                      listen: false)
                                  .failColor = value;
                            },
                          ),
                          ColorIcon(
                            color: Provider.of<SettingsManager>(context,
                                    listen: false)
                                .skipColor,
                            icon: Icons.last_page,
                            defaultColor: HabitColors.skip,
                            onPicked: (value) {
                              Provider.of<SettingsManager>(context,
                                      listen: false)
                                  .skipColor = value;
                            },
                          )
                        ],
                      ),
                    ),
                    ListTile(
                      title: const Text("Backup"),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MaterialButton(
                            onPressed: () async {
                              Provider.of<HabitsManager>(context, listen: false)
                                  .createBackup();
                            },
                            child: const Text(
                              'Create',
                              style: TextStyle(
                                  decoration: TextDecoration.underline),
                            ),
                          ),
                          const VerticalDivider(
                            thickness: 1,
                            indent: 20,
                            endIndent: 20,
                            color: Colors.grey,
                          ),
                          MaterialButton(
                            onPressed: () async {
                              showRestoreDialog(context);
                            },
                            child: const Text(
                              'Restore',
                              style: TextStyle(
                                  decoration: TextDecoration.underline),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ListTile(
                      title: const Text("Onboarding"),
                      onTap: () {
                        // navigateToOnboarding(context);
                        Provider.of<AppStateManager>(context, listen: false)
                            .goOnboarding(true);
                      },
                    ),
                    if (FirebaseAuth.instance.currentUser != null)
                      ListTile(
                        leading: const Icon(Icons.delete_forever, color: Colors.red),
                        title: const Text('Delete Account', style: TextStyle(color: Colors.red)),
                        subtitle: const Text('Permanently delete your account and associated data'),
                        onTap: _deleteAccount,
                      ),
                    ListTile(
                      title: const Text("About"),
                      onTap: () {
                        showAboutDialog(
                          context: context,
                          applicationIcon: Image.asset(
                            "assets/images/icon.png",
                            width: 55,
                            height: 55,
                          ),
                          applicationName: 'Rysolve',
                          applicationVersion: _packageInfo.version,
                          applicationLegalese: '©2023 Rysolve',
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.only(top: 15),
                              child: RichText(
                                text: TextSpan(
                                  style: Theme.of(context).textTheme.bodyMedium,
                                  children: [
                                    TextSpan(
                                      style: const TextStyle(
                                          color: Colors.blue,
                                          decoration: TextDecoration.underline),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
