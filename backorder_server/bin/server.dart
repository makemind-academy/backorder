import 'dart:convert';
import 'dart:io';

import 'package:mcp_server/mcp_server.dart';

import 'serve_bundle.dart';

/// backorder_server — a bike-parts order that ships in parts.
///
/// Charging the whole order when the first box leaves takes money for parts
/// that may not arrive for weeks, or ever. So each line is charged when it
/// ships; a line on backorder is not charged; and a backordered line can be
/// cancelled free until it ships. A shipped line cannot be cancelled here —
/// that is a return. The order's charged total is always the sum of its
/// shipped lines.
void main(List<String> args) async {
  // Relative paths below are the server folder's, wherever the server is started from.
  Directory.current = File.fromUri(Platform.script).parent.parent;
  const config = McpServerConfig(
    name: 'Backorder',
    version: '1.0.0',
    capabilities: ServerCapabilities(
      tools: ToolsCapability(listChanged: true),
      resources: ResourcesCapability(listChanged: true),
    ),
  );
  final server = McpServer.createServer(config);
  BackorderServer(server).register();
  registerBundleUi(server, '../backorder.mbd');
  final transport = McpServer.createStdioTransport().get();
  server.connect(transport);
  // A stdio server lives as long as its client: when the client closes
  // the connection, the process ends with it.
  await transport.onClose;
  exit(0);
}

class Line {
  Line(this.item, this.cents, this.inStock);

  final String item;
  final int cents;
  bool inStock;
  var state = 'ordered';
}

class BackorderServer {
  BackorderServer(this.server);

  final Server server;

  final _lines = [
    Line('chain', 3200, true),
    Line('brake pads', 1800, true),
    Line('rear hub', 8900, false),
  ];
  final _charges = <String>[];

  String _money(int c) => '\$${c ~/ 100}.${(c % 100).toString().padLeft(2, '0')}';
  Line? _find(String item) => _lines.where((l) => l.item == item).firstOrNull;
  int get _charged => _lines.where((l) => l.state == 'shipped').fold(0, (a, l) => a + l.cents);

  void _tool(String name, String description, Map<String, Object> props, String Function(Map<String, dynamic>) run) {
    server.addTool(
      name: name,
      description: description,
      inputSchema: {'type': 'object', 'properties': props},
      handler: (args) async => _state(notice: run(args)),
    );
  }

  void _ship(Line l) {
    l.state = 'shipped';
    _charges.add('charged ${_money(l.cents)} · ${l.item} shipped');
  }

  void register() {
    _tool('bo.state', 'The order', {}, (_) => '');
    _tool('bo.dispatch', 'Ship what is in stock; the rest goes on backorder', {}, (_) {
      final sent = <String>[], waiting = <String>[];
      for (final l in _lines.where((l) => l.state == 'ordered')) {
        if (l.inStock) {
          _ship(l);
          sent.add(l.item);
        } else {
          l.state = 'backorder';
          waiting.add(l.item);
        }
      }
      if (sent.isEmpty && waiting.isEmpty) return 'nothing left to dispatch';
      return 'shipped ${sent.join(', ')}${waiting.isEmpty ? '' : ' · on backorder: ${waiting.join(', ')} (not charged)'}';
    });
    _tool('bo.restock', 'A backordered item arrives and ships', {'item': {'type': 'string'}}, (a) {
      final l = _find(a['item'] as String);
      if (l == null) return 'refused: no line ${a['item']}';
      if (l.state != 'backorder') return 'refused: ${l.item} is not on backorder';
      l.inStock = true;
      _ship(l);
      return '${l.item} arrived and shipped · charged ${_money(l.cents)}';
    });
    _tool('bo.cancel', 'Cancel a line', {'item': {'type': 'string'}}, (a) {
      final l = _find(a['item'] as String);
      if (l == null) return 'refused: no line ${a['item']}';
      if (l.state == 'shipped') return 'refused: ${l.item} has shipped · send it back as a return';
      if (l.state == 'cancelled') return 'refused: ${l.item} is already cancelled';
      l.state = 'cancelled';
      return '${l.item} cancelled · nothing was charged for it';
    });
  }

  CallToolResult _state({String notice = ''}) {
    final ordered = _lines.where((l) => l.state != 'cancelled').fold(0, (a, l) => a + l.cents);
    return CallToolResult(content: [
      TextContent(
        text: jsonEncode({
          'lines': [for (final l in _lines) {'line': '${l.item} · ${_money(l.cents)} · ${l.state}'}],
          'charged': 'charged ${_money(_charged)} of ${_money(ordered)} ordered',
          'charges': [for (final c in _charges) {'line': c}],
          'notice': notice,
        }),
      )
    ]);
  }
}
