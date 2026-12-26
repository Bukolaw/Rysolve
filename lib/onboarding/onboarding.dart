
import 'package:flutter/material.dart';
import 'package:introduction_screen/introduction_screen.dart';
import 'package:provider/provider.dart';
import 'package:rysolve/constants.dart';
import 'package:rysolve/settings/settings_manager.dart';

class Onboarding extends StatelessWidget {
  Onboarding({super.key});

  static const Color green = HabitColors.primary;
  static const Color lightGreen = Color(0xFFEAF8EA);

  final List<PageViewModel> listPagesViewModel = [
    PageViewModel(
      titleWidget: const Text(
        'Create and organise your goals',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
      image: const _GoalPreview(),
      bodyWidget: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Text(
          'Add your goals, set a routine and choose a reward to keep you motivated.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, height: 1.5),
        ),
      ),
    ),
    PageViewModel(
      titleWidget: const Text(
        'Log your progress daily',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
      image: const _CalendarPreview(),
      bodyWidget: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Text(
          'Check off your days, record how you did, add comments and keep your streaks going.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, height: 1.5),
        ),
      ),
    ),
    PageViewModel(
      titleWidget: const Text(
        'See your progress and stay motivated',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
      image: const _StatsPreview(),
      bodyWidget: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Text(
          'Review your goal calendars and statistics to see how far you have come.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, height: 1.5),
        ),
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return IntroductionScreen(
      pages: listPagesViewModel,
      done: const Text(
        'Get Started',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      onDone: () {
        if (Provider.of<SettingsManager>(context, listen: false)
            .getSeenOnboarding) {
          Navigator.pop(context);
        } else {
          Provider.of<SettingsManager>(context, listen: false)
              .setSeenOnboarding = true;
        }
      },
      next: const Icon(Icons.arrow_forward),
      showSkipButton: true,
      skip: const Text('Skip'),
      dotsDecorator: const DotsDecorator(
        activeColor: green,
        color: Color(0xFFD5DDD5),
        size: Size(9, 9),
        activeSize: Size(11, 11),
      ),
    );
  }
}

class _GoalPreview extends StatelessWidget {
  const _GoalPreview();

  @override
  Widget build(BuildContext context) {
    return _PreviewContainer(
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.flag_outlined, color: HabitColors.primary, size: 25),
              SizedBox(width: 10),
              Text(
                'New Goal',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              Spacer(),
              Icon(Icons.add_circle, color: HabitColors.primary, size: 30),
            ],
          ),
          const Divider(height: 25),
          _PreviewRow(
            icon: Icons.track_changes,
            title: 'Goal',
            subtitle: 'Read 12 books this year',
          ),
          const Divider(),
          _PreviewRow(
            icon: Icons.calendar_month,
            title: 'Routine',
            subtitle: 'Daily',
          ),
          const Divider(),
          _PreviewRow(
            icon: Icons.card_giftcard,
            title: 'Reward',
            subtitle: 'A reward for your effort',
          ),
        ],
      ),
    );
  }
}

class _CalendarPreview extends StatelessWidget {
  const _CalendarPreview();

  @override
  Widget build(BuildContext context) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return _PreviewContainer(
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.menu_book, color: HabitColors.primary, size: 25),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Read 12 books',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(Icons.chevron_right),
            ],
          ),
          const Divider(height: 25),
          const Text(
            'Your goal calendar',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          const SizedBox(height: 18),
          Row(
            children: days
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              _CalendarCell(done: true),
              _CalendarCell(done: true),
              _CalendarCell(),
              _CalendarCell(done: true),
              _CalendarCell(),
              _CalendarCell(done: true),
              _CalendarCell(),
            ],
          ),
          const SizedBox(height: 10),
          const Row(
            children: [
              _CalendarCell(done: true),
              _CalendarCell(),
              _CalendarCell(skip: true),
              _CalendarCell(done: true),
              _CalendarCell(done: true),
              _CalendarCell(),
              _CalendarCell(done: true),
            ],
          ),
          const SizedBox(height: 18),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 15,
            runSpacing: 10,
            children: [
              _LegendItem(
                icon: Icons.check_circle,
                label: 'Successful',
                color: HabitColors.primary,
              ),
              _LegendItem(
                icon: Icons.last_page,
                label: 'Skip',
                color: HabitColors.skip,
              ),
              _LegendItem(
                icon: Icons.chat_bubble_outline,
                label: 'Comment',
                color: HabitColors.orange,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatsPreview extends StatelessWidget {
  const _StatsPreview();

  @override
  Widget build(BuildContext context) {
    return _PreviewContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.insights, color: HabitColors.primary, size: 25),
              SizedBox(width: 10),
              Text(
                'My Progress',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Center(
            child: Column(
              children: [
                Icon(
                  Icons.donut_large,
                  color: HabitColors.primary,
                  size: 76,
                ),
                SizedBox(height: 8),
                Text(
                  'Goal progress',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const Divider(height: 30),
          const _PreviewRow(
            icon: Icons.local_fire_department,
            title: 'Streaks',
            subtitle: 'Follow your consistency',
          ),
          const Divider(),
          const _PreviewRow(
            icon: Icons.emoji_events_outlined,
            title: 'Goal achievements',
            subtitle: 'Celebrate your milestones',
          ),
          const Divider(),
          const _PreviewRow(
            icon: Icons.bar_chart,
            title: 'Statistics',
            subtitle: 'Review your progress',
          ),
        ],
      ),
    );
  }
}

class _PreviewContainer extends StatelessWidget {
  final Widget child;

  const _PreviewContainer({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE5EEE5)),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withOpacity(0.09),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _PreviewRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _PreviewRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF8EA),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: HabitColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right, color: Colors.black45),
      ],
    );
  }
}

class _CalendarCell extends StatelessWidget {
  final bool done;
  final bool skip;

  const _CalendarCell({this.done = false, this.skip = false});

  @override
  Widget build(BuildContext context) {
    final color = done
        ? HabitColors.primary
        : skip
            ? HabitColors.skip
            : const Color(0xFFF0F2F0);

    return Expanded(
      child: Container(
        height: 34,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(7),
        ),
        child: done
            ? const Icon(Icons.check, color: Colors.white, size: 18)
            : skip
                ? const Icon(Icons.last_page, color: Colors.white, size: 18)
                : null,
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _LegendItem({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 17),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
