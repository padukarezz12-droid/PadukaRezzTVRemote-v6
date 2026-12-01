part of 'remote_home.dart';

class _DashboardMetric extends StatelessWidget {
  const _DashboardMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 11),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(color: textSecondary, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class _DashboardAction extends StatelessWidget {
  const _DashboardAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: panel,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TvAppShortcut {
  const _TvAppShortcut(this.name, this.packageName, this.icon);
  final String name;
  final String packageName;
  final IconData icon;
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({
    required this.connected,
    required this.connecting,
    required this.title,
    required this.host,
    required this.onTap,
    this.onDisconnect,
  });

  final bool connected;
  final bool connecting;
  final String title;
  final String host;
  final VoidCallback onTap;
  final VoidCallback? onDisconnect;

  @override
  Widget build(BuildContext context) {
    final color = connected ? accent : Colors.orangeAccent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      child: Material(
        color: panel,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.tv_rounded, color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: connecting ? Colors.orangeAccent : color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            connecting
                                ? 'Menyambungkan...'
                                : connected
                                ? 'Terhubung${host.isNotEmpty ? ' • $host' : ''}'
                                : 'Belum terhubung • Ketuk untuk memilih TV',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (connecting)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (connected)
                  IconButton(
                    onPressed: onDisconnect,
                    tooltip: 'Putuskan',
                    icon: Icon(
                      Icons.link_off_rounded,
                      color: textSecondary,
                    ),
                  )
                else
                  Icon(
                    Icons.chevron_right_rounded,
                    color: textSecondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dpad extends StatelessWidget {
  const _Dpad({
    required this.onUp,
    required this.onDown,
    required this.onLeft,
    required this.onRight,
    required this.onCenter,
    required this.onHoldUp,
    required this.onHoldDown,
    required this.onHoldLeft,
    required this.onHoldRight,
    required this.onReleaseUp,
    required this.onReleaseDown,
    required this.onReleaseLeft,
    required this.onReleaseRight,
  });

  final VoidCallback onUp, onDown, onLeft, onRight, onCenter;
  final VoidCallback onHoldUp, onHoldDown, onHoldLeft, onHoldRight;
  final VoidCallback onReleaseUp, onReleaseDown, onReleaseLeft, onReleaseRight;

  Widget _key(
    IconData icon,
    VoidCallback tap,
    VoidCallback hold,
    VoidCallback release, {
    double size = 66,
  }) {
    return GestureDetector(
      onTap: tap,
      onLongPressStart: (_) => hold(),
      onLongPressEnd: (_) => release(),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: panelSoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderSubtle),
        ),
        child: Icon(icon, color: textPrimary, size: 29),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 258,
      height: 258,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1420),
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        children: [
          _key(Icons.keyboard_arrow_up_rounded, onUp, onHoldUp, onReleaseUp),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _key(
                Icons.keyboard_arrow_left_rounded,
                onLeft,
                onHoldLeft,
                onReleaseLeft,
              ),
              GestureDetector(
                onTap: onCenter,
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [accent, const Color(0xFF168E9C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.24),
                        blurRadius: 20,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.circle,
                    color: textPrimary,
                    size: 15,
                  ),
                ),
              ),
              _key(
                Icons.keyboard_arrow_right_rounded,
                onRight,
                onHoldRight,
                onReleaseRight,
              ),
            ],
          ),
          const Spacer(),
          _key(
            Icons.keyboard_arrow_down_rounded,
            onDown,
            onHoldDown,
            onReleaseDown,
          ),
        ],
      ),
    );
  }
}

class _Touchpad extends StatelessWidget {
  const _Touchpad({
    required this.onSwipeUp,
    required this.onSwipeDown,
    required this.onSwipeLeft,
    required this.onSwipeRight,
    required this.onTap,
  });
  final VoidCallback onSwipeUp, onSwipeDown, onSwipeLeft, onSwipeRight, onTap;

  @override
  Widget build(BuildContext context) {
    Offset? start;
    return GestureDetector(
      onTap: onTap,
      onPanStart: (details) => start = details.localPosition,
      onPanEnd: (details) {
        if (start == null) return;
        final delta = details.localPosition - start!;
        if (delta.distance < 18) return;
        if (delta.dx.abs() > delta.dy.abs()) {
          delta.dx > 0 ? onSwipeRight() : onSwipeLeft();
        } else {
          delta.dy > 0 ? onSwipeDown() : onSwipeUp();
        }
      },
      child: Container(
        width: double.infinity,
        height: 116,
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderSubtle),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.gesture_rounded, color: accent, size: 27),
            SizedBox(height: 6),
            Text(
              'Geser untuk navigasi • Ketuk untuk OK',
              style: TextStyle(color: textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareControl extends StatelessWidget {
  const _SquareControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? accent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Ink(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: borderSubtle),
        ),
        child: Column(
          children: [
            Icon(icon, color: resolvedColor, size: 21),
            const SizedBox(height: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                color: textSecondary,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: highlighted ? accent.withValues(alpha: 0.18) : panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: highlighted
                    ? accent.withValues(alpha: 0.55)
                    : borderSubtle,
              ),
            ),
            child: Icon(
              icon,
              color: highlighted ? accent : textPrimary,
              size: 27,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              color: textSecondary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaButton extends StatelessWidget {
  const _MediaButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: emphasized ? accent.withValues(alpha: 0.18) : panel,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: emphasized ? accent : borderSubtle,
                  ),
                ),
                child: Icon(
                  icon,
                  color: emphasized ? accent : textPrimary,
                  size: 24,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 8, color: textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerticalControl extends StatelessWidget {
  const _VerticalControl({
    required this.title,
    required this.topIcon,
    required this.bottomIcon,
    required this.middleIcon,
    required this.onTop,
    required this.onBottom,
    required this.onMiddle,
    required this.middleLabel,
  });
  final String title;
  final IconData topIcon, bottomIcon, middleIcon;
  final VoidCallback onTop, onBottom, onMiddle;
  final String middleLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1,
              color: textSecondary,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton.filledTonal(
                onPressed: onTop,
                icon: Icon(topIcon),
                style: IconButton.styleFrom(backgroundColor: panelSoft),
              ),
              IconButton(
                onPressed: onMiddle,
                icon: Icon(middleIcon, color: accent),
                tooltip: middleLabel,
              ),
              IconButton.filledTonal(
                onPressed: onBottom,
                icon: Icon(bottomIcon),
                style: IconButton.styleFrom(backgroundColor: panelSoft),
              ),
            ],
          ),
          Text(
            middleLabel,
            style: TextStyle(fontSize: 8, color: textMuted),
          ),
        ],
      ),
    );
  }
}

class _NumberPad extends StatelessWidget {
  const _NumberPad({
    required this.onNumber,
    required this.onBackspace,
    required this.onEnter,
  });
  final ValueChanged<int> onNumber;
  final VoidCallback onBackspace;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 12,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 9,
        mainAxisSpacing: 9,
        childAspectRatio: 2.15,
      ),
      itemBuilder: (context, index) {
        if (index == 9 || index == 11) {
          final isBackspace = index == 9;
          return OutlinedButton(
            onPressed: isBackspace ? onBackspace : onEnter,
            style: OutlinedButton.styleFrom(
              backgroundColor: panel,
              side: BorderSide(color: borderSubtle),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Icon(
              isBackspace
                  ? Icons.backspace_outlined
                  : Icons.keyboard_return_rounded,
            ),
          );
        }
        final number = index == 10 ? 0 : index + 1;
        return OutlinedButton(
          onPressed: () => onNumber(number),
          style: OutlinedButton.styleFrom(
            backgroundColor: panel,
            side: BorderSide(color: borderSubtle),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(
            '$number',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        );
      },
    );
  }
}

class _SystemChip extends StatelessWidget {
  const _SystemChip(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(icon, color: accent, size: 17),
      label: Text(label),
      backgroundColor: panel,
      side: BorderSide(color: borderSubtle),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });
  final IconData icon;
  final String title, subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: panelSoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: accent),
          const SizedBox(height: 8),
          Text(title, style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}
