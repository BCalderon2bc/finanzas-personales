import 'package:flutter/material.dart';
import 'card_identity_layout.dart';

/// Personaliza únicamente la representación visual. No escribe datos.
class CardIdentityArtwork extends StatelessWidget {
  const CardIdentityArtwork({
    super.key,
    required this.productId,
    required this.card,
    required this.artwork,
  });
  final String productId;
  final Map<String, dynamic> card;
  final Widget artwork;
  @override
  Widget build(BuildContext context) {
    final layout = cardIdentityLayouts[productId];
    if (layout == null) return artwork;
    final name = cardIdentityName(card), ending = cardIdentityEnding(card);
    return LayoutBuilder(
      builder: (context, box) {
        final size = fittedIdentitySize(
          box.maxWidth,
          box.maxHeight,
          layout.aspectRatio,
        );
        if (size.width == 0) return artwork;
        final color = layout.dark ? const Color(0xFF251A0C) : Colors.white;
        Widget label(
          String value,
          CardTextArea area,
          double fontSize, {
          bool number = false,
        }) => Positioned(
          left: size.width * area.left,
          top: size.height * area.top,
          width: size.width * area.width,
          height: size.height * area.height,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: color,
                fontSize: size.width * fontSize,
                height: number && layout.verticalNumber ? 1.28 : 1.1,
                fontWeight: number ? FontWeight.w700 : FontWeight.w600,
                fontFamily: number ? 'monospace' : null,
                letterSpacing: number ? size.width * .002 : size.width * .001,
                shadows: [
                  Shadow(
                    color: layout.dark
                        ? const Color(0x66FFF0B3)
                        : const Color(0x66000000),
                    offset: Offset(size.width * .002, size.width * .002),
                    blurRadius: .6,
                  ),
                ],
              ),
            ),
          ),
        );
        return Semantics(
          label: [
            if (name.isNotEmpty) name,
            if (ending.isNotEmpty) 'Tarjeta terminada en $ending',
          ].join('. '),
          image: true,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: Center(
                child: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.hardEdge,
                    children: [
                      artwork,
                      if (name.isNotEmpty)
                        label(name, layout.name, layout.nameSize),
                      if (ending.isNotEmpty)
                        label(
                          cardIdentityNumber(ending, productId),
                          layout.number,
                          layout.numberSize,
                          number: true,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
