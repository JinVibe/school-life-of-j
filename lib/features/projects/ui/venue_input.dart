import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../data/venue_catalog.dart';
import '../data/venue_search_repository.dart';
import '../domain/venue.dart';

/// 학회/저널 입력칸. 입력하면 바로 아래에 후보가 뜬다.
///
/// 1) 내장 목록(약어 앞글자만 쳐도 나옴)을 즉시
/// 2) 두 글자 이상이면 잠시 뒤 OpenAlex 검색 결과를 그 아래에
/// 고르지 않고 직접 입력한 값도 그대로 저장된다.
class VenueInput extends ConsumerStatefulWidget {
  const VenueInput({
    super.key,
    required this.controller,
    this.label = '목표 학회/저널',
  });

  final TextEditingController controller;
  final String label;

  @override
  ConsumerState<VenueInput> createState() => _VenueInputState();
}

class _VenueInputState extends ConsumerState<VenueInput> {
  static const _debounce = Duration(milliseconds: 350);

  final _focus = FocusNode();
  Timer? _timer;
  var _local = const <Venue>[];
  var _remote = const <Venue>[];
  var _loading = false;

  /// 방금 고른 값이면 후보를 다시 띄우지 않는다.
  String? _picked;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _picked = null;
    final q = text.trim();
    _timer?.cancel();
    final id = ++_requestId;
    setState(() {
      _local = q.isEmpty ? const [] : searchVenues(q, venueCatalog);
      _remote = const [];
      _loading = q.length >= 2;
    });
    if (q.length < 2) return;
    _timer = Timer(_debounce, () async {
      final found = await ref.read(venueSearchRepositoryProvider).search(q);
      if (!mounted || id != _requestId) return;
      setState(() {
        _remote = found;
        _loading = false;
      });
    });
  }

  void _pick(Venue v) {
    widget.controller.text = v.value;
    widget.controller.selection = TextSelection.collapsed(
      offset: v.value.length,
    );
    _timer?.cancel();
    _requestId++;
    setState(() {
      _picked = v.value;
      _local = const [];
      _remote = const [];
      _loading = false;
    });
    _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text.trim();
    final options = mergeVenues(_local, _remote);
    final show =
        _focus.hasFocus &&
        text.isNotEmpty &&
        text != _picked &&
        (options.isNotEmpty || _loading);

    // 후보 목록도 입력칸의 일부로 묶는다. 묶지 않으면 후보를 누르는 순간
    // "바깥을 눌렀다"며 포커스가 풀리고 목록이 사라져서 선택이 안 된다.
    return TextFieldTapRegion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: widget.controller,
            focusNode: _focus,
            onChanged: _onChanged,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: '약어나 이름 (예: CHI, Journal of Marketing)',
            ),
          ),
          if (show)
            Container(
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.divider),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final v in options)
                    _OptionRow(venue: v, onTap: () => _pick(v)),
                  if (_loading)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '다른 학회/저널 찾는 중…',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.venue, required this.onTap});

  final Venue venue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final acronym = venue.acronym;
    final caption = [
      if (acronym != null) venue.name,
      ?venue.caption,
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              acronym ?? venue.name,
              style: acronym != null
                  ? textTheme.titleSmall
                  : textTheme.bodyMedium,
            ),
            if (caption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
