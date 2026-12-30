import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefsName = 'vehicle_form';
const _dataKey = 'data';
const _siteOptions = ['大崎車哨', '日月紅哨', '欣達哨', '亞東哨'];
const _shiftOptions = ['日班', '夜班'];
const _channel = MethodChannel('vehicle_report/save');

const _cHeader = Color(0xFF1F3A5F);
const _cPill = Color(0xFF2F4D77);
const _cPillBorder = Color(0xFF5A7AA8);
const _cLabel = Color(0xFF1F3A5F);
const _cText = Color(0xFF1F2A38);
const _cNum = Color(0xFF5A6B80);
const _cTable = Color(0xFF4472C4);
const _cDivider = Color(0xFFE3E8EF);

void main() {
  runApp(const VehicleReportApp());
}

class VehicleReportApp extends StatelessWidget {
  const VehicleReportApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '車輛回報',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF2F5F9),
        colorSchemeSeed: _cHeader,
      ),
      home: const ReportPage(),
    );
  }
}

class _RowData {
  final TextEditingController name = TextEditingController();
  final TextEditingController qty = TextEditingController();

  _RowData([String n = '', String q = '']) {
    name.text = n;
    qty.text = q;
  }

  void dispose() {
    name.dispose();
    qty.dispose();
  }
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> with WidgetsBindingObserver {
  SharedPreferences? _prefs;
  final TextEditingController _ticket = TextEditingController(text: '49');
  final List<_RowData> _rows = [];
  final ScrollController _scroll = ScrollController();

  String _site = _siteOptions.first;
  String _shift = '夜班';
  Timer? _saveTimer;
  bool _loading = true;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    for (final r in _rows) {
      r.dispose();
    }
    _ticket.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _save();
    }
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;

    final savedShift = prefs.getString('shift');
    if (savedShift != null && _shiftOptions.contains(savedShift)) {
      _shift = savedShift;
    }
    final savedSite = prefs.getString('site');
    if (savedSite != null && _siteOptions.contains(savedSite)) {
      _site = savedSite;
    }

    var ticket = '49';
    List<_RowData>? loaded;
    final raw = prefs.getString('$_prefsName.$_dataKey') ?? prefs.getString(_dataKey);
    if (raw != null) {
      try {
        final obj = jsonDecode(raw) as Map<String, dynamic>;
        ticket = (obj['ticket'] ?? '49').toString();
        final arr = obj['rows'];
        if (arr is List) {
          loaded = [];
          for (final item in arr) {
            if (item is Map) {
              loaded.add(_RowData(
                (item['n'] ?? '').toString(),
                (item['q'] ?? '').toString(),
              ));
            }
          }
        }
      } catch (_) {
        loaded = null;
      }
    }

    if (loaded == null || loaded.isEmpty) {
      loaded = const [
        ['貨車', '16'],
        ['壓送車', '1'],
        ['混泥車', '59'],
        ['水車', '2'],
        ['山貓', '3'],
        ['板車', '6'],
        ['吊車', '1'],
        ['', ''],
        ['', ''],
        ['', ''],
        ['', ''],
        ['', ''],
      ].map((d) => _RowData(d[0], d[1])).toList();
    }

    if (!mounted) {
      for (final r in loaded) {
        r.dispose();
      }
      return;
    }
    setState(() {
      _ticket.text = ticket;
      _rows
        ..clear()
        ..addAll(loaded!);
      _loading = false;
    });
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  Future<void> _save({bool toast = false}) async {
    if (_loading) return;
    final prefs = _prefs;
    if (prefs == null) return;
    final payload = {
      'ticket': _ticket.text.trim(),
      'rows': [
        for (final r in _rows)
          {'n': r.name.text, 'q': r.qty.text},
      ],
      'shift': _shift,
      'site': _site,
    };
    await prefs.setString('$_prefsName.$_dataKey', jsonEncode(payload));
    await prefs.setString('shift', _shift);
    await prefs.setString('site', _site);
    if (toast && mounted) {
      _snack('已儲存');
    }
  }

  int _total() {
    var total = 0;
    for (final r in _rows) {
      final q = r.qty.text.trim();
      if (q.isEmpty) continue;
      total += int.tryParse(q) ?? 0;
    }
    return total;
  }

  String _dateText() {
    var d = DateTime.now();
    if (_shift == '夜班') {
      d = d.subtract(const Duration(days: 1));
    }
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.month)}/${two(d.day)}';
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 2),
      ));
  }

  void _addRow() {
    setState(() {
      _rows.add(_RowData());
    });
    _scheduleSave();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _removeLastRow() async {
    if (_rows.length <= 1) {
      _snack('至少保留一列');
      return;
    }
    final last = _rows.last;
    final n = last.name.text.trim();
    final q = last.qty.text.trim();
    final hasData = n.isNotEmpty || q.isNotEmpty;
    if (hasData) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text('最後一列還有資料（${n.isEmpty ? '未填車種' : n} $q），確定要刪除嗎？'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('刪除')),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    setState(() {
      _rows.removeLast().dispose();
    });
    _scheduleSave();
  }

  Future<void> _onSavePressed() async {
    if (_exporting) return;
    await _save(toast: true);
    await _exportImage();
  }

  Future<void> _exportImage() async {
    setState(() => _exporting = true);
    try {
      final width = MediaQuery.of(context).size.width;
      final bytes = await _renderReport(
        width: width,
        site: _site,
        shift: _shift,
        dateText: _dateText(),
        ticket: _ticket.text.trim(),
        rows: [
          for (final r in _rows) (r.name.text, r.qty.text),
        ],
        total: _total(),
      );
      final now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final name = '車輛回報_${now.year}${two(now.month)}${two(now.day)}_'
          '${two(now.hour)}${two(now.minute)}${two(now.second)}.jpg';

      if (Platform.isAndroid) {
        try {
          final path = await _channel.invokeMethod<String>('saveImage', {
            'bytes': bytes,
            'name': name,
          });
          if (path != null && path.isNotEmpty) {
            _snack('已儲存，圖片存在 Download/車輛回報');
            return;
          }
        } catch (_) {
          // Fall through to the share sheet.
        }
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/jpeg')],
        text: '車輛回報',
      ));
    } catch (e) {
      _snack('圖片產生失敗：$e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: _buildCard(),
              ),
            ),
            _buildButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    const pillStyle = TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold);
    const arrowStyle = TextStyle(color: Colors.white, fontSize: 14);
    return Container(
      color: _cHeader,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Row(
        children: [
          _pillDropdown(
            value: _site,
            width: 102,
            items: _siteOptions,
            onChanged: (v) {
              setState(() => _site = v);
              _scheduleSave();
            },
          ),
          const Padding(
            padding: EdgeInsets.only(left: 1),
            child: Text('▾', style: arrowStyle),
          ),
          Text(' ${_dateText()} ', style: pillStyle),
          _pillDropdown(
            value: _shift,
            width: 58,
            items: _shiftOptions,
            onChanged: (v) {
              setState(() => _shift = v);
              _scheduleSave();
            },
          ),
          const Padding(
            padding: EdgeInsets.only(left: 1),
            child: Text('▾', style: arrowStyle),
          ),
          const Flexible(
            child: Text(
              ' 車輛回報',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: pillStyle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillDropdown({
    required String value,
    required double width,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) {
    return PopupMenuButton<String>(
      tooltip: '',
      padding: EdgeInsets.zero,
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (ctx) => [
        for (final item in items)
          PopupMenuItem<String>(
            value: item,
            height: 44,
            child: Text(item, style: const TextStyle(fontSize: 18, color: _cLabel)),
          ),
      ],
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        decoration: BoxDecoration(
          color: _cPill,
          border: Border.all(color: _cPillBorder),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Center(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '車單數',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _cLabel),
                ),
              ),
              SizedBox(
                width: 90,
                child: TextField(
                  controller: _ticket,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _cLabel),
                  decoration: _fieldDecoration(
                    fill: const Color(0xFFFFF2CC),
                    border: const Color(0xFFD9B44A),
                    radius: 8,
                  ),
                  onChanged: (_) => _scheduleSave(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 34,
            decoration: BoxDecoration(
              color: _cTable,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Center(
                    child: Text('編號', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Text('車種', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                  ),
                ),
                SizedBox(
                  width: 84,
                  child: Center(
                    child: Text('數量', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 6),
              itemCount: _rows.length,
              itemBuilder: (ctx, i) => _rowWidget(i),
            ),
          ),
          Container(height: 1, color: _cDivider),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '合計',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _cLabel),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9EAD3),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_total()}',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFFC00000)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowWidget(int index) {
    final row = _rows[index];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Center(
              child: Text('${index + 1}', style: const TextStyle(fontSize: 14, color: _cNum)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 2, right: 6),
              child: TextField(
                controller: row.name,
                maxLines: 1,
                style: const TextStyle(fontSize: 15, color: _cText),
                decoration: _fieldDecoration(
                  fill: Colors.white,
                  border: const Color(0xFFD9DEE7),
                  hint: '車種',
                ).copyWith(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                ),
                onChanged: (_) => _scheduleSave(),
              ),
            ),
          ),
          SizedBox(
            width: 84,
            child: TextField(
              controller: row.qty,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              maxLines: 1,
              style: const TextStyle(fontSize: 15, color: _cText),
              decoration: _fieldDecoration(
                fill: const Color(0xFFFFF7D6),
                border: const Color(0xFFE0C77A),
              ),
              onChanged: (_) {
                setState(() {});
                _scheduleSave();
              },
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required Color fill,
    required Color border,
    double radius = 6,
    String? hint,
  }) {
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: fill,
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 15, color: Color(0xFFA9B4C2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: _cTable, width: 1.5),
      ),
    );
  }

  Widget _buildButtons() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: _button(
              '新增一列',
              primary: false,
              onPressed: _addRow,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _button(
              '減一列',
              primary: false,
              onPressed: _removeLastRow,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _button(
              _exporting ? '儲存中…' : '儲存',
              primary: true,
              onPressed: _exporting ? null : _onSavePressed,
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(String text, {required bool primary, required VoidCallback? onPressed}) {
    return SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: primary ? const Color(0xFF2F6DB5) : Colors.white,
          foregroundColor: primary ? Colors.white : _cLabel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: primary ? BorderSide.none : const BorderSide(color: Color(0xFFB7C5D8)),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          padding: EdgeInsets.zero,
        ),
        child: Text(text),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Report image renderer (manual Canvas drawing so the whole table is exported,
// even rows hidden by the on-screen scroll view). Mirrors buildPrintView() in
// the original Android app.
// ---------------------------------------------------------------------------

Future<Uint8List> _renderReport({
  required double width,
  required String site,
  required String shift,
  required String dateText,
  required String ticket,
  required List<(String, String)> rows,
  required int total,
}) async {
  const scale = 3.0;
  const headerH = 60.0;
  const cardLeft = 12.0;
  const cardTopPad = 10.0;
  const cardBottomPad = 10.0;
  const rowH = 38.0;
  const fieldH = 32.0;
  const totalRowH = 46.0;

  final cardRight = width - 12.0;
  final innerLeft = cardLeft + 12.0;
  final innerRight = cardRight - 12.0;

  final ticketY = headerH + 12.0 + cardTopPad;
  final tableY = ticketY + fieldH + 8.0;
  final rowsTop = tableY + 34.0 + 6.0;
  final rowsBottom = rowsTop + rows.length * rowH;
  final dividerY = rowsBottom + 6.0;
  final totalY = dividerY + 1.0;
  final cardBottom = totalY + totalRowH + cardBottomPad;
  final height = cardBottom + 8.0;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(scale);

  // Page background.
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width, height),
    Paint()..color = const Color(0xFFF2F5F9),
  );

  // Header bar.
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width, headerH),
    Paint()..color = _cHeader,
  );

  const pillStyle = TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold);
  const arrowStyle = TextStyle(color: Colors.white, fontSize: 14);
  const pillH = 30.0;
  final cy = headerH / 2;

  double x = 14;
  _drawRounded(canvas, Rect.fromLTWH(x, cy - pillH / 2, 102, pillH), _cPill, _cPillBorder, 6);
  _drawText(canvas, site, pillStyle, Rect.fromLTWH(x, cy - pillH / 2, 102, pillH));
  x += 102;
  _drawText(canvas, '▾', arrowStyle, Rect.fromLTWH(x + 1, cy - 10, 10, 20));
  x += 12;
  final dateStyle = pillStyle;
  final dateW = _measure('$dateText  ', dateStyle);
  _drawText(canvas, ' $dateText ', dateStyle, Rect.fromLTWH(x, cy - 12, dateW + 10, 24));
  x += dateW + 10;
  _drawRounded(canvas, Rect.fromLTWH(x, cy - pillH / 2, 58, pillH), _cPill, _cPillBorder, 6);
  _drawText(canvas, shift, pillStyle, Rect.fromLTWH(x, cy - pillH / 2, 58, pillH));
  x += 58;
  _drawText(canvas, '▾', arrowStyle, Rect.fromLTWH(x + 1, cy - 10, 10, 20));
  x += 12;
  _drawText(canvas, ' 車輛回報', pillStyle, Rect.fromLTWH(x, cy - 12, cardRight - x, 24), align: TextAlign.left);

  // Card.
  _drawRounded(
    canvas,
    Rect.fromLTWH(cardLeft, headerH + 12, cardRight - cardLeft, cardBottom - (headerH + 12)),
    Colors.white,
    null,
    12,
  );

  // Ticket row.
  _drawText(
    canvas,
    '車單數',
    const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _cLabel),
    Rect.fromLTWH(innerLeft, ticketY, 150, fieldH),
    align: TextAlign.left,
  );
  final ticketBox = Rect.fromLTWH(innerRight - 90, ticketY, 90, fieldH);
  _drawRounded(canvas, ticketBox, const Color(0xFFFFF2CC), const Color(0xFFD9B44A), 8);
  _drawText(
    canvas,
    ticket,
    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _cLabel),
    ticketBox,
  );

  // Table header.
  final tableBox = Rect.fromLTWH(innerLeft, tableY, innerRight - innerLeft, 34);
  _drawRounded(canvas, tableBox, _cTable, null, 6);
  const thStyle = TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold);
  _drawText(canvas, '編號', thStyle, Rect.fromLTWH(innerLeft, tableY, 44, 34));
  _drawText(canvas, '車種', thStyle, Rect.fromLTWH(innerLeft + 44, tableY, innerRight - 84 - innerLeft - 44, 34));
  _drawText(canvas, '數量', thStyle, Rect.fromLTWH(innerRight - 84, tableY, 84, 34));

  // Rows.
  const numStyle = TextStyle(fontSize: 14, color: _cNum);
  const cellStyle = TextStyle(fontSize: 15, color: _cText);
  final nameLeft = innerLeft + 44 + 2;
  final nameRight = innerRight - 84 - 6;
  for (var i = 0; i < rows.length; i++) {
    final y = rowsTop + i * rowH;
    final nameBox = Rect.fromLTWH(innerLeft, y + 3, 44, fieldH);
    _drawText(canvas, '${i + 1}', numStyle, nameBox);

    final box = Rect.fromLTWH(nameLeft, y + 3, nameRight - nameLeft, fieldH);
    _drawRounded(canvas, box, Colors.white, const Color(0xFFD9DEE7), 6);
    _drawText(
      canvas,
      rows[i].$1,
      cellStyle,
      box.deflate(0).translate(0, 0),
      align: TextAlign.left,
      paddingLeft: 8,
      ellipsis: true,
    );

    final qtyBox = Rect.fromLTWH(innerRight - 84, y + 3, 84, fieldH);
    _drawRounded(canvas, qtyBox, const Color(0xFFFFF7D6), const Color(0xFFE0C77A), 6);
    _drawText(canvas, rows[i].$2, cellStyle, qtyBox);
  }

  // Divider.
  canvas.drawRect(
    Rect.fromLTWH(innerLeft, dividerY, innerRight - innerLeft, 1),
    Paint()..color = _cDivider,
  );

  // Total.
  _drawText(
    canvas,
    '合計',
    const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _cLabel),
    Rect.fromLTWH(innerLeft, totalY, 150, totalRowH),
    align: TextAlign.left,
  );
  const totalStyle = TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFFC00000));
  final totalText = '$total';
  final tw = _measure(totalText, totalStyle);
  final boxW = (tw + 24).clamp(60.0, double.infinity);
  final totalBox = Rect.fromLTWH(innerRight - boxW, totalY + 4, boxW, 34);
  _drawRounded(canvas, totalBox, const Color(0xFFD9EAD3), null, 8);
  _drawText(canvas, totalText, totalStyle, totalBox);

  final picture = recorder.endRecording();
  final image = await picture.toImage((width * scale).ceil(), (height * scale).ceil());
  final pngData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final decoded = img.decodePng(pngData!.buffer.asUint8List())!;
  final jpg = img.encodeJpg(decoded, quality: 95);
  return Uint8List.fromList(jpg);
}

void _drawRounded(Canvas canvas, Rect rect, Color fill, Color? border, double radius) {
  final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
  canvas.drawRRect(rrect, Paint()..color = fill);
  if (border != null) {
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }
}

double _measure(String text, TextStyle style) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  return tp.width;
}

void _drawText(
  Canvas canvas,
  String text,
  TextStyle style,
  Rect box, {
  TextAlign align = TextAlign.center,
  bool ellipsis = false,
  double paddingLeft = 0,
}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: align,
    maxLines: 1,
    ellipsis: ellipsis ? '…' : null,
  );
  tp.layout(maxWidth: box.width - paddingLeft);
  final dx = switch (align) {
    TextAlign.left => box.left + paddingLeft,
    TextAlign.right => box.right - tp.width,
    _ => box.left + paddingLeft + (box.width - paddingLeft - tp.width) / 2,
  };
  tp.paint(canvas, Offset(dx, box.top + (box.height - tp.height) / 2));
}
