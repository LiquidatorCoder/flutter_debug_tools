import 'package:example/src/demo_theme.dart';
import 'package:flutter/material.dart';

class LayoutScreen extends StatelessWidget {
  const LayoutScreen({super.key});

  static const String route = '/layout';

  static const List<(String, String, Color)> _products = <(String, String, Color)>[
    ('Desk lamp', r'$48', Color(0xFFF7A250)),
    ('Notebook', r'$12', Color(0xFFE24A79)),
    ('Headphones', r'$129', Color(0xFF5A3386)),
    ('Water bottle', r'$24', Color(0xFF2A9D8F)),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Layout and color')),
      body: DemoList(
        children: <Widget>[
          const DemoHint(
            'Turn on Size info and tap a card, then tap again to select what is around it. '
            'Use the color picker on the swatches, or turn on Debug paint.',
          ),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  for (final (String name, String price, Color color) in _products)
                    SizedBox(
                      width: width,
                      child: _ProductCard(name: name, price: price, color: color),
                    ),
                ],
              );
            },
          ),
          const DemoHeading('Gradient'),
          Container(
            height: 96,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFFF7A250), Color(0xFFE24A79), Color(0xFF5A3386)],
              ),
            ),
          ),
          const DemoHeading('Rotated and scaled'),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Transform.rotate(
                angle: -0.12,
                child: const Chip(label: Text('Transforms are measured too')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.name, required this.price, required this.color});

  final String name;
  final String price;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              height: 88,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
            ),
            const SizedBox(height: 12),
            Text(name, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(price, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }
}
