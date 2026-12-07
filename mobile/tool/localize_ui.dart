// One-time, reviewable migration: emits patches; never writes source files.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

class Migration extends RecursiveAstVisitor<void> {
  Migration(this.source);
  final String source;
  final edits = <(int, int, String)>[];
  final removed = <int>{};

  void unconst(AstNode node) {
    for (AstNode? parent = node; parent != null; parent = parent.parent) {
      final token = switch (parent) {
        InstanceCreationExpression() => parent.keyword,
        ListLiteral() => parent.constKeyword,
        SetOrMapLiteral() => parent.constKeyword,
        _ => null,
      };
      if (token?.lexeme == 'const' && removed.add(token!.offset)) {
        edits.add((token.offset, token.length, ''));
      }
    }
  }

  void wrap(Expression expression, String prefix, String suffix) {
    unconst(expression);
    edits.add((expression.offset, 0, prefix));
    edits.add((expression.end, 0, suffix));
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type.name.lexeme;
    process(node, type, node.argumentList, node.constructorName.type);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null) {
      process(node, node.methodName.name, node.argumentList, node.methodName);
    }
    super.visitMethodInvocation(node);
  }

  void process(
    AstNode node,
    String type,
    ArgumentList arguments,
    AstNode nameNode,
  ) {
    if (type == 'Text') {
      edits.add((nameNode.offset, 4, 'AppText'));
    }
    if (type == 'SelectableText' && arguments.arguments.isNotEmpty) {
      wrap(arguments.arguments.first, 'tr(context, ', ')');
    }
    if (type == 'InputDecoration' && node.parent is! DefaultFormalParameter) {
      unconst(node);
      edits.add((node.end, 0, '.localized(context)'));
    }
    for (final argument in arguments.arguments.whereType<NamedExpression>()) {
      final name = argument.name.label.name;
      if (name == 'tooltip' ||
          name == 'semanticsLabel' ||
          name == 'label' &&
              [
                'NavigationDestination',
                'BottomNavigationBarItem',
                'Semantics',
                'SnackBarAction',
              ].contains(type)) {
        wrap(argument.expression, 'tr(context, ', ')');
      }
      if (name == 'validator' &&
          ['TextFormField', 'MaterialSelectField'].contains(type)) {
        wrap(argument.expression, 'localizedValidator(context, ', ')');
      }
    }
  }
}

void main(List<String> args) {
  final path = args.single;
  final source = File(path).readAsStringSync();
  final visitor = Migration(source);
  parseString(content: source).unit.accept(visitor);
  if (visitor.edits.isEmpty) return;
  var updated = source;
  visitor.edits.sort((a, b) => b.$1.compareTo(a.$1));
  for (final edit in visitor.edits) {
    updated = updated.replaceRange(edit.$1, edit.$1 + edit.$2, edit.$3);
  }
  final directory = File(path).absolute.parent.path;
  final localization = Directory('lib/core/localization').absolute.path;
  // Resolve imports relative to the current source directory.
  final from = directory.split('/');
  final to = localization.split('/');
  var shared = 0;
  while (shared < from.length &&
      shared < to.length &&
      from[shared] == to[shared]) {
    shared++;
  }
  final relative = [
    ...List.filled(from.length - shared, '..'),
    ...to.skip(shared),
  ].join('/');
  updated =
      "import '$relative/localized_widgets.dart';\nimport '$relative/translations.dart';\n$updated";
  stdout.write(
    '*** Begin Patch\n*** Update File: ${File(path).absolute.path}\n@@\n',
  );
  for (final line in source.trimRight().split('\n')) {
    stdout.writeln('-$line');
  }
  for (final line in updated.trimRight().split('\n')) {
    stdout.writeln('+$line');
  }
  stdout.writeln('*** End Patch');
}
