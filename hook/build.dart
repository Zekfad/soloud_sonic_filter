import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';


void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) {
      return;
    }

    final targetOS = input.config.code.targetOS;

    final flags = <String>[
      // Strip internal symbols; only symbols marked EXPORT are visible
      if (targetOS != OS.windows) '-fvisibility=hidden',
      // Fast floating-point math for real-time DSP loops on mobile
      if (targetOS == OS.android || targetOS == OS.iOS) '-ffast-math',
      // Link standard math library on Android
      if (targetOS == OS.android) '-lm',
      // Strip debug symbols in release builds on Unix/Android targets
      if (targetOS == OS.android || targetOS == OS.linux) '-Wl,--strip-debug',
    ];

    final builder = CBuilder.library(
      name: 'soloud_sonic',
      assetName: 'src/bindings.dart',
      language: .cpp,
      std: 'c++17',
      sources: [
        'src/sonic/sonic.c',
        'src/sonic_filter.cpp',
      ],
      includes: [ 'src', ],
      flags: flags,
      cppLinkStdLib: targetOS == OS.android ? 'c++_static' : null,
      optimizationLevel: .o3,
    );

    await builder.run(input: input, output: output);
  });
}
