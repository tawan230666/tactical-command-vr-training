import 'package:flutter/material.dart';
import 'mission_report.dart';

String reportDate(DateTime? date) {
  if (date == null) return 'ไม่ระบุวันที่';
  final d = date.toLocal();
  return '${d.day}/${d.month}/${d.year + 543}';
}

String reportTime(DateTime? date) {
  if (date == null) return '--:--';
  final d = date.toLocal();
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String reportDuration(int seconds) =>
    '${seconds ~/ 3600} ชม. ${(seconds % 3600) ~/ 60} นาที ${seconds % 60} วินาที';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({required this.loadReports, super.key});
  final Future<List<MissionReport>> Function() loadReports;
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Future<List<MissionReport>> _reports;
  DateTime? _date;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _reports = widget.loadReports();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('สรุปผลการฝึก'),
      actions: [
        IconButton(
          tooltip: 'โหลดใหม่',
          onPressed: () => setState(_reload),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<MissionReport>>(
      future: _reports,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('โหลดประวัติไม่สำเร็จ กรุณาตรวจสอบการเชื่อมต่อ'),
                TextButton(
                  onPressed: () => setState(_reload),
                  child: const Text('ลองใหม่'),
                ),
              ],
            ),
          );
        }
        final all = [...snapshot.data ?? <MissionReport>[]]
          ..sort(
            (a, b) => (b.startedAt ?? b.endedAt ?? DateTime(1970)).compareTo(
              a.startedAt ?? a.endedAt ?? DateTime(1970),
            ),
          );
        if (all.isEmpty) {
          return const Center(child: Text('ยังไม่มีรายงานการฝึกที่บันทึก'));
        }
        final reports = all
            .where(
              (r) =>
                  _date == null ||
                  reportDate(r.startedAt ?? r.endedAt) == reportDate(_date),
            )
            .toList();
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('ทั้งหมด ${all.length} ครั้ง'),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                          _date == null ? 'เลือกวันที่ฝึก' : reportDate(_date),
                        ),
                        onPressed: () async {
                          final dates =
                              all
                                  .map((r) => r.startedAt ?? r.endedAt)
                                  .whereType<DateTime>()
                                  .map((d) => d.toLocal())
                                  .toList()
                                ..sort();
                          if (dates.isEmpty) return;
                          final date = await showDatePicker(
                            context: context,
                            initialDate: _date ?? dates.last,
                            firstDate: dates.first,
                            lastDate: dates.last,
                            helpText: 'เลือกวันที่ฝึก',
                            cancelText: 'ยกเลิก',
                            confirmText: 'เลือก',
                          );
                          if (date != null && mounted) {
                            setState(() => _date = date);
                          }
                        },
                      ),
                      if (_date != null)
                        TextButton(
                          onPressed: () => setState(() => _date = null),
                          child: const Text('แสดงทุกวัน'),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: reports.isEmpty
                      ? const Center(child: Text('ไม่มีการฝึกในวันที่เลือก'))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          itemCount: reports.length,
                          itemBuilder: (context, index) {
                            final r = reports[index];
                            final date = reportDate(r.startedAt ?? r.endedAt);
                            final showDate =
                                index == 0 ||
                                date !=
                                    reportDate(
                                      reports[index - 1].startedAt ??
                                          reports[index - 1].endedAt,
                                    );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (showDate)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    child: Text(
                                      'วันที่ $date',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.all(16),
                                    leading: const Icon(
                                      Icons.assessment_outlined,
                                    ),
                                    title: Text(
                                      'การฝึกเวลา ${reportTime(r.startedAt)} – ${reportTime(r.endedAt)}',
                                    ),
                                    subtitle: Text(
                                      '${reportDuration(r.elapsedSeconds)} • ${r.members.length} คน\n'
                                      '${r.feedback.isEmpty ? 'ไม่มีข้อเสนอแนะ' : r.feedback}',
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            MissionReportScreen(report: r),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class MissionReportScreen extends StatelessWidget {
  const MissionReportScreen({required this.report, super.key});
  final MissionReport report;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('ผลการฝึกแต่ละคน')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'วันที่ ${reportDate(report.startedAt ?? report.endedAt)}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              '${reportTime(report.startedAt)} – ${reportTime(report.endedAt)} • ${reportDuration(report.elapsedSeconds)}',
            ),
            const SizedBox(height: 16),
            const Text(
              'ข้อเสนอแนะผู้ประเมิน',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(report.feedback.isEmpty ? 'ไม่มีข้อเสนอแนะ' : report.feedback),
            const SizedBox(height: 20),
            const Text(
              'กราฟชีพจรจากข้อมูลที่บันทึก (BPM)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const Text(
              'ค่าเฉลี่ยคำนวณจากตัวอย่างที่มีข้อมูล ไม่ใช่คะแนนผ่านหรือไม่ผ่านการฝึก',
            ),
            if (report.members.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('รอบนี้ไม่มีข้อมูลผู้ฝึกหรือสัญญาณชีพที่บันทึก'),
              ),
            for (final member in report.members) _MemberCard(member: member),
          ],
        ),
      ),
    ),
  );
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.member});
  final MemberReport member;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${member.id} • ${member.name}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(member.position),
          const SizedBox(height: 16),
          if (member.samples.isEmpty)
            const Text('ไม่มีข้อมูลชีพจรที่ใช้สรุปได้ในครั้งนี้')
          else ...[
            _Bar(
              label: 'ต่ำสุด',
              value: member.minimum.toDouble(),
              color: Colors.tealAccent,
            ),
            _Bar(
              label: 'เฉลี่ย',
              value: member.average,
              color: Colors.lightBlueAccent,
            ),
            _Bar(
              label: 'สูงสุด',
              value: member.maximum.toDouble(),
              color: Colors.amberAccent,
            ),
            const Text(
              'สเกลเดียวกันทุกคน: 0–250 BPM',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            Text(
              '${member.samples.length} ตัวอย่าง • ช่วงข้อมูล '
              '${reportTime(member.samples.first.at)}–${reportTime(member.samples.last.at)}',
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('ดูชีพจรตามช่วงเวลา'),
              children: [_Timeline(samples: member.samples)],
            ),
          ],
        ],
      ),
    ),
  );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.value, required this.color});
  final String label;
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      label: '$label ${value.toStringAsFixed(0)} BPM',
      child: Row(
        children: [
          SizedBox(width: 52, child: Text(label)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: (value / 250).clamp(0, 1),
                minHeight: 18,
                color: color,
                backgroundColor: color.withValues(alpha: .12),
              ),
            ),
          ),
          SizedBox(
            width: 76,
            child: Text(
              '${value.toStringAsFixed(0)} BPM',
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Equal time buckets preserve gaps and avoid implying continuous measurements.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.samples});
  final List<HeartSample> samples;
  @override
  Widget build(BuildContext context) {
    final start = samples.first.at.millisecondsSinceEpoch;
    final span = samples.last.at.millisecondsSinceEpoch - start;
    final count = span == 0 ? 1 : 8;
    final bins = List.generate(count, (_) => <int>[]);
    for (final sample in samples) {
      final index = span == 0
          ? 0
          : (((sample.at.millisecondsSinceEpoch - start) * count) ~/ (span + 1))
                .clamp(0, count - 1);
      bins[index].add(sample.bpm);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('ค่าเฉลี่ยในแต่ละช่วงเวลา • — หมายถึงไม่มีข้อมูล'),
        const SizedBox(height: 8),
        for (var i = 0; i < count; i++) ...[
          Text(
            '${reportTime(DateTime.fromMillisecondsSinceEpoch(start + (span * i ~/ count)))}'
            ' – ${reportTime(DateTime.fromMillisecondsSinceEpoch(start + (span * (i + 1) ~/ count)))}',
            style: const TextStyle(fontSize: 12),
          ),
          if (bins[i].isEmpty)
            const Text('— ไม่มีข้อมูล')
          else
            _Bar(
              label: '${i + 1}',
              value: bins[i].reduce((a, b) => a + b) / bins[i].length,
              color: Colors.lightBlueAccent,
            ),
        ],
      ],
    );
  }
}
