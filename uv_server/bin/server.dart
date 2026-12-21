import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mcp_server/mcp_server.dart';

import 'serve_bundle.dart';

/// uv_server — the UV steriliser on a farm's borehole water.
///
/// A UV lamp kills nothing until it has warmed up, and nothing at all once it
/// has failed; water that passes it then goes on to the taps untreated, and
/// it looks the same. A screen that opens the valve and then finds out about
/// the lamp is late. So the steriliser's controller itself lets water through
/// only once the lamp is ready: it refuses to open the valve while the lamp
/// is off or warming up and says how long is left, and it closes the valve
/// the moment the lamp fails, and before the lamp is switched off. The screen
/// asks and shows the controller's own answers. The controller is
/// `../uv/uv`, a C stand-in — there is no hardware. The fail and replace
/// buttons stand in for the lamp, labelled so.
void main(List<String> args) async {
  // Relative paths below are the server folder's, wherever the server is started from.
  Directory.current = File.fromUri(Platform.script).parent.parent;
  const config = McpServerConfig(
    name: 'Lamp Warmup',
    version: '1.0.0',
    capabilities: ServerCapabilities(
      tools: ToolsCapability(listChanged: true),
      resources: ResourcesCapability(listChanged: true, subscribe: true),
    ),
  );
  final server = McpServer.createServer(config);
  final uv = UvServer(server)..register();
  registerBundleUi(server, '../lamp_warmup.mbd');
  final transport = McpServer.createStdioTransport().get();
  server.connect(transport);
  await uv.start('../uv/uv');
  // A stdio server lives as long as its client: when the client closes
  // the connection, the process ends with it.
  await transport.onClose;
  exit(0);
}

class UvServer {
  UvServer(this.server);

  final Server server;

  static const _uri = 'farm://borehole/steriliser';

  late Process _proc;
  String? _lamp;
  var _left = 0;
  var _valve = false;

  /// Reports seen with the valve open and the lamp not ready. The controller never makes one.
  var _untreated = 0;
  final _log = <String>[];

  Future<void> start(String path) async {
    _proc = await Process.start(path, const []);
    _proc.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      final m = jsonDecode(line) as Map;
      if (m.containsKey('event')) {
        _log.add('controller: ${m['event']}');
      } else {
        _lamp = m['lamp'] as String;
        _left = (m['left'] as num).toInt();
        _valve = m['valve'] as bool;
        if (_valve && _lamp != 'ready') _untreated++;
      }
      server.notifyResourceUpdated(_uri);
    });
  }

  String get _lampLine => switch (_lamp) {
        null => 'waiting for the controller',
        'off' => 'lamp off',
        'warming' => 'LAMP WARMING UP · ${(_left * 0.3).toStringAsFixed(1)} s to go',
        'ready' => 'lamp ready',
        _ => 'LAMP FAILED',
      };

  Map<String, Object> state() => {
        'lamp': _lampLine,
        'alert': _lamp == 'failed' || _lamp == 'warming',
        'valve': _lamp == null ? '' : (_valve ? 'valve OPEN · treated water flowing' : 'valve closed'),
        'untreated': 'reports with the valve open and the lamp not ready: $_untreated',
        'log': [for (final l in _log) {'line': l}],
        'source': 'C stand-in steriliser controller, UV lamp and valve, no hardware',
      };

  void register() {
    server.addResource(
      uri: _uri,
      name: 'Borehole steriliser',
      description: 'The lamp, the valve and the controller log',
      mimeType: 'application/json',
      handler: (uri, params) async => ReadResourceResult(contents: [
        ResourceContentInfo(uri: _uri, mimeType: 'application/json', text: jsonEncode(state())),
      ]),
    );
    void tool(String name, String description, String line) {
      server.addTool(
        name: name,
        description: description,
        inputSchema: const {'type': 'object', 'properties': {}},
        handler: (args) async {
          if (line.isNotEmpty) _proc.stdin.writeln(line);
          return CallToolResult(content: [TextContent(text: jsonEncode(state()))]);
        },
      );
    }

    tool('uv.state', 'The steriliser, as the resource shows it', '');
    tool('uv.lamp_on', 'Ask the controller to switch the lamp on', 'lamp on');
    tool('uv.lamp_off', 'Ask the controller to switch the lamp off', 'lamp off');
    tool('uv.open', 'Ask the controller to open the water valve', 'open');
    tool('uv.close', 'Ask the controller to close the water valve', 'close');
    tool('uv.fail', 'Stand-in: the lamp burns out', 'fail');
    tool('uv.replace', 'Stand-in: the lamp is replaced', 'replace');
  }
}
