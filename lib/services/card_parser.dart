import '../models/business_card.dart';
import 'ocr_service.dart';

/// A parsed card plus a confidence flag for every card field.
class ParsedCard {
  const ParsedCard({required this.card, required this.confidence});

  final BusinessCard card;
  final Map<String, bool> confidence;
}

/// Converts OCR lines into editable business-card fields using line geometry
/// and separate front/back image groups.
class CardParser {
  static final RegExp _emailPattern = RegExp(
    r'[A-Z0-9.!#$%&\x27*+/=?^_`{|}~-]+@[A-Z0-9.-]+\.[A-Z]{2,}',
    caseSensitive: false,
  );
  static final RegExp _phoneLabelPattern = RegExp(
    r'\b(?:telephone|mobile|phone|tel|mob|cell|call|ph|m|t)\b\s*[:.\-]?\s*',
    caseSensitive: false,
  );
  static final RegExp _phoneTokenPattern = RegExp(
    r'(?<![A-Za-z0-9])(?:\+|00)?[0-9XxOoIlS][0-9XxOoIlS\s().-]{4,}[0-9XxOoIlS](?![A-Za-z0-9])',
  );
  static final RegExp _websitePattern = RegExp(
    r'(?:(?:https?://)?(?:www\.)?)(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}(?:/[^\s,;]*)?',
    caseSensitive: false,
  );
  static final RegExp _pinPattern = RegExp(r'\b\d{3}\s?\d{3}\b');
  static final RegExp _designationPattern = RegExp(
    r'\b(?:co[ -]?founder|founder|ceo|cto|cfo|cio|manager|director|engineer|developer|consultant|sales|marketing|proprietor|prop\.?|partner|executive|owner|head|lead|president|professor|fellow|scientist|researcher|officer|architect|accountant|chairman|secretary|analyst|designer|lawyer|advocate|intern|principal|teacher)\b',
    caseSensitive: false,
  );
  static final RegExp _companyMarkerPattern = RegExp(
    r'\b(?:pvt|private|ltd|limited|llp|inc|incorporated|corp|corporation|technology|technologies|solutions|enterprise|enterprises|industry|industries|service|services|group|associates|traders|institute|university|college|bank|hospital)\b',
    caseSensitive: false,
  );
  static final RegExp _addressCuePattern = RegExp(
    r'\b(?:road|rd\.?|street|st\.?|sector|floor|nagar|near|plot|block|opp\.?|opposite|gate|halt|colony|marg|lane|avenue|cross|bypass|market|village|district|dist\.?|pin|postal|postcode)\b',
    caseSensitive: false,
  );
  static final RegExp _taglinePattern = RegExp(
    r'\b(?:your|satisfaction|priority|quality|trusted|trust|best|leading|welcome|solutions for|we provide|we are|since 19|since 20)\b',
    caseSensitive: false,
  );
  static final RegExp _productPattern = RegExp(
    r'\b(?:manufacturer|manufactarer|all kinds of|raw materials|machineries|disposable|water bottle|paper plates|product|products|deals in|deals with)\b',
    caseSensitive: false,
  );
  static final RegExp _departmentPattern = RegExp(
    r'\b(?:geospatial|department|dept\.?|division|branch|faculty|school of|engineering|computer science|civil science)\b',
    caseSensitive: false,
  );

  static const Set<String> _companyMarkers = {
    'private',
    'limited',
    'enterprise',
    'enterprises',
    'technology',
    'technologies',
    'solutions',
    'industry',
    'industries',
    'services',
    'service',
    'group',
    'associates',
    'traders',
    'institute',
    'university',
    'college',
    'bank',
    'hospital',
    'corporation',
    'corp',
    'inc',
    'llp',
  };

  static const List<String> _locationNames = [
    'andhra pradesh',
    'arunachal pradesh',
    'assam',
    'bihar',
    'chhattisgarh',
    'goa',
    'gujarat',
    'haryana',
    'himachal pradesh',
    'jharkhand',
    'kerala',
    'madhya pradesh',
    'maharashtra',
    'manipur',
    'meghalaya',
    'mizoram',
    'nagaland',
    'odisha',
    'punjab',
    'rajasthan',
    'sikkim',
    'tamil nadu',
    'telangana',
    'tripura',
    'uttar pradesh',
    'uttarakhand',
    'west bengal',
    'andaman and nicobar',
    'chandigarh',
    'dadra and nagar haveli',
    'daman and diu',
    'jammu and kashmir',
    'ladakh',
    'lakshadweep',
    'puducherry',
    'alipurduar',
    'hubballi',
    'hubli',
    'jateswr',
    'jateshwar',
    'roorkee',
    'india',
    'karnataka',
    'delhi',
    'mumbai',
    'kolkata',
    'chennai',
    'hyderabad',
    'bengaluru',
    'bangalore',
    'pune',
    'ahmedabad',
    'jaipur',
    'lucknow',
    'noida',
    'gurugram',
    'gurgaon',
    'dehradun',
    'haridwar',
    'rudrapur',
    'agra',
    'indore',
    'bhopal',
    'surat',
    'patna',
    'guwahati',
    'thiruvananthapuram',
  ];

  static const Set<String> _namePrefixes = {
    'dr',
    'mr',
    'mrs',
    'ms',
    'miss',
    'er',
    'ca',
    'cs',
  };

  /// Parses safely, returning empty fields and low confidence when the OCR
  /// result is empty, too short, or does not resemble card information.
  ParsedCard parse(OcrResult result) {
    final entries = _buildEntries(result);
    final used = <int>{};
    final noteParts = <String>[];
    final extractedEmails = <String>[];
    final extractedPhones = <_PhoneCandidate>[];
    final websites = <String>[];
    final addressParts = <String>[];
    final designations = <_DesignationCandidate>[];
    final companyCandidates = <_CompanyCandidate>[];

    for (final entry in entries) {
      final emails = _emailsIn(entry.text);
      if (emails.isNotEmpty) {
        used.add(entry.id);
        extractedEmails.addAll(emails);
      }

      final textWithoutEmails = _removeMatches(entry.text, _emailPattern);
      final phoneResult = _phonesIn(textWithoutEmails);
      if (phoneResult.candidates.isNotEmpty) {
        used.add(entry.id);
        extractedPhones.addAll(
          phoneResult.candidates.map(
            (candidate) => candidate.copyWith(entryId: entry.id),
          ),
        );
      }

      final textWithoutPhone = _removeMatches(
        textWithoutEmails,
        _phoneTokenPattern,
      );
      final websiteMatches = _websitesIn(textWithoutPhone);
      if (websiteMatches.isNotEmpty) {
        used.add(entry.id);
        websites.addAll(websiteMatches);
      }
    }

    final email = _unique(extractedEmails).firstOrNull ?? '';
    final extraEmails = _unique(extractedEmails).skip(1).toList();
    for (final extraEmail in extraEmails) {
      noteParts.add(extraEmail);
    }

    final uniquePhones = _uniquePhoneCandidates(extractedPhones);
    final preferredPhone =
        uniquePhones.where((phone) => phone.isMobile).firstOrNull ??
        uniquePhones.firstOrNull;
    final phone = preferredPhone?.value ?? '';
    for (final extraPhone in uniquePhones.where(
      (candidate) => candidate != preferredPhone,
    )) {
      noteParts.add(extraPhone.value);
    }

    final website = _unique(websites).firstOrNull ?? '';
    for (final extraWebsite in _unique(websites).skip(1)) {
      noteParts.add(extraWebsite);
    }

    final addressGroups = <List<_LineEntry>>[];
    var currentAddressGroup = <_LineEntry>[];
    int? currentAddressImageIndex;

    void finishAddressGroup() {
      if (currentAddressGroup.isNotEmpty) {
        addressGroups.add(currentAddressGroup);
        currentAddressGroup = <_LineEntry>[];
        currentAddressImageIndex = null;
      }
    }

    for (final entry in entries) {
      if (used.contains(entry.id)) {
        finishAddressGroup();
        continue;
      }
      if (_isAddressLine(entry.text)) {
        if (currentAddressImageIndex != null &&
            currentAddressImageIndex != entry.line.imageIndex) {
          finishAddressGroup();
        }
        currentAddressImageIndex = entry.line.imageIndex;
        currentAddressGroup.add(entry);
        used.add(entry.id);
      } else {
        finishAddressGroup();
      }
    }
    finishAddressGroup();
    addressParts.addAll(
      addressGroups
          .map(
            (group) => group
                .map((entry) => _cleanAddressLine(entry.text))
                .where((line) => line.isNotEmpty)
                .join(', '),
          )
          .where((group) => group.isNotEmpty),
    );

    final organizationHints = <String>[];
    for (final entry in entries) {
      if (used.contains(entry.id)) continue;
      final designation = _designationIn(entry.text);
      if (designation == null) continue;

      used.add(entry.id);
      designations.add(designation.copyWith(entryId: entry.id));
      if (designation.organizationHint.isNotEmpty) {
        organizationHints.add(designation.organizationHint);
      }
    }

    final companyLineIds = <int>{};
    for (final entry in entries) {
      if (used.contains(entry.id)) continue;
      final candidate = _companyIn(entry);
      if (candidate == null) continue;

      companyCandidates.add(candidate);
      companyLineIds.add(entry.id);
    }

    final chosenCompany = _chooseCompany(companyCandidates);
    if (chosenCompany != null) {
      used.add(chosenCompany.entryId);
    }
    final company = chosenCompany?.text ?? organizationHints.firstOrNull ?? '';
    final companyConfident = chosenCompany?.confident ?? false;

    final chosenDesignation = _chooseDesignation(designations);
    final designation = chosenDesignation?.text ?? '';
    if (chosenDesignation != null) {
      used.add(chosenDesignation.entryId);
    }

    final preferredNameEntryIds = <int>{};
    for (final entry in entries) {
      final extracted = _nameAfterDesignation(entry.text);
      if (extracted != null) {
        final synthetic = entry.copyWith(text: extracted);
        if (_isPersonName(synthetic.text, company)) {
          preferredNameEntryIds.add(entry.id);
        }
      }
    }

    final nameCandidates = <_NameCandidate>[];
    for (final entry in entries) {
      if (companyLineIds.contains(entry.id)) continue;
      final text = _nameAfterDesignation(entry.text) ?? entry.text;
      if (!_isPersonName(text, company)) continue;
      if (_isAddressLine(entry.text) ||
          _taglinePattern.hasMatch(entry.text) ||
          _productPattern.hasMatch(entry.text) ||
          _departmentPattern.hasMatch(entry.text)) {
        continue;
      }

      final normalized = _normalizeComparable(text);
      final isAllCaps =
          text == text.toUpperCase() &&
          RegExp(r'[A-Z]').hasMatch(text) &&
          !_hasNamePrefix(text);
      if (isAllCaps) continue;
      if (normalized.isEmpty || normalized == _normalizeComparable(company)) {
        continue;
      }

      final imageEntries = entries
          .where((other) => other.line.imageIndex == entry.line.imageIndex)
          .toList();
      final firstTop = imageEntries.isEmpty
          ? entry.line.top
          : imageEntries.first.line.top;
      final heightScore = entry.line.height * 2.0;
      final topScore = (100 - ((entry.line.top - firstTop) / 10))
          .clamp(0, 100)
          .toDouble();
      final prefixScore = _hasNamePrefix(text) ? 8.0 : 0.0;
      final sideScore = entry.line.imageIndex == 0 ? 2.0 : 0.0;
      final proprietorNameScore = preferredNameEntryIds.contains(entry.id)
          ? 40.0
          : 0.0;
      nameCandidates.add(
        _NameCandidate(
          entryId: entry.id,
          text: text.trim(),
          score:
              heightScore +
              topScore +
              prefixScore +
              sideScore +
              proprietorNameScore,
        ),
      );
    }

    nameCandidates.sort((a, b) => b.score.compareTo(a.score));
    final chosenName = nameCandidates.firstOrNull;
    final name = chosenName?.text ?? '';
    if (chosenName != null) {
      used.add(chosenName.entryId);
    }

    var companyValue = company;
    var companyValueConfident = companyConfident;
    if (companyValue.isEmpty) {
      final fallback = _largestRemainingCompanyLine(
        entries,
        used,
        companyLineIds,
        name,
      );
      if (fallback != null) {
        companyValue = fallback.text;
        companyValueConfident = false;
        used.add(fallback.id);
      }
    }

    final notes = <String>[...noteParts];
    for (final entry in entries) {
      if (used.contains(entry.id)) continue;
      var text = _cleanNoteLine(entry.text);
      if (text.isEmpty || _isPunctuationGarbage(text)) continue;
      if (_normalizeComparable(text) == _normalizeComparable(companyValue) ||
          _normalizeComparable(text) == _normalizeComparable(name)) {
        continue;
      }
      text = _removeKnownLabels(text);
      if (text.isNotEmpty && !_isPunctuationGarbage(text)) {
        notes.add(text);
      }
    }

    final noteValue = _unique(notes).join(', ');
    final card = BusinessCard(
      name: name,
      designation: designation,
      company: companyValue,
      phone: phone,
      email: email,
      website: website,
      address: addressParts.join(', '),
      notes: noteValue,
      scannedAt: DateTime.now(),
    );

    return ParsedCard(
      card: card,
      confidence: Map<String, bool>.unmodifiable({
        'name': name.isNotEmpty,
        'designation': designation.isNotEmpty,
        'company': companyValue.isNotEmpty && companyValueConfident,
        'phone': phone.isNotEmpty && !(preferredPhone?.isMasked ?? false),
        'email': email.isNotEmpty,
        'website': website.isNotEmpty,
        'address': card.address.isNotEmpty,
        'notes': noteValue.isNotEmpty,
        'scannedAt': true,
      }),
    );
  }

  List<_LineEntry> _buildEntries(OcrResult result) {
    final sourceLines = result.lines.isNotEmpty
        ? result.lines
        : result.fullText
              .split(RegExp(r'\r?\n'))
              .where((line) => line.trim().isNotEmpty)
              .toList()
              .asMap()
              .entries
              .map(
                (entry) => OcrLine(
                  text: entry.value,
                  top: entry.key * 20.0,
                  left: 0,
                  width: entry.value.length * 8.0,
                  height: 16,
                  imageIndex: 0,
                  imagePath: '',
                ),
              )
              .toList();

    final entries = sourceLines
        .asMap()
        .entries
        .map((entry) => _LineEntry(id: entry.key, line: entry.value))
        .where((entry) => entry.text.trim().isNotEmpty)
        .toList();
    entries.sort((a, b) {
      final imageOrder = a.line.imageIndex.compareTo(b.line.imageIndex);
      if (imageOrder != 0) return imageOrder;
      final topOrder = a.line.top.compareTo(b.line.top);
      if (topOrder != 0) return topOrder;
      return a.line.left.compareTo(b.line.left);
    });
    return entries;
  }

  List<String> _emailsIn(String text) {
    final normalized = text
        .replaceAll(RegExp(r'\s*\(\s*at\s*\)\s*', caseSensitive: false), '@')
        .replaceAll(RegExp(r'\s*@\s*'), '@')
        .replaceAllMapped(
          RegExp(r',\s*(com|in|net|org|edu|co\.in)\b', caseSensitive: false),
          (match) => '.${match[1]}',
        )
        .replaceAll(RegExp(r'\s*\.\s*'), '.');
    final values = <String>[];
    for (final match in _emailPattern.allMatches(normalized)) {
      final email = match.group(0)?.toLowerCase().trim();
      if (email != null && email.isNotEmpty) values.add(email);
    }
    return values;
  }

  _PhoneResult _phonesIn(String text) {
    final hasLabel = _phoneLabelPattern.hasMatch(text);
    final withoutLabels = text.replaceAll(_phoneLabelPattern, ' ');
    final isClearlyNumberLine =
        hasLabel ||
        withoutLabels.replaceAll(RegExp(r'[0-9XxOoIlS\s+().:/-]'), '').isEmpty;
    if (!isClearlyNumberLine) return const _PhoneResult([]);

    final candidates = <_PhoneCandidate>[];
    for (final segment in withoutLabels.split(RegExp(r'[/;|]'))) {
      for (final match in _phoneTokenPattern.allMatches(segment)) {
        final raw = match.group(0)?.trim();
        if (raw == null) continue;
        final candidate = _normalizePhone(raw);
        if (candidate != null) candidates.add(candidate);
      }
    }
    return _PhoneResult(candidates);
  }

  _PhoneCandidate? _normalizePhone(String raw) {
    final compact = raw.replaceAll(RegExp(r'\s+'), '');
    final masked = RegExp(r'[xX]').hasMatch(compact);
    if (masked) {
      final digits = compact.replaceAll(RegExp(r'\D'), '').length;
      final visible = compact.replaceAll(RegExp(r'[^0-9xX]'), '');
      if (digits < 2 || visible.length < 8 || visible.length > 15) return null;
      return _PhoneCandidate(
        value: raw.trim(),
        isMobile: false,
        isMasked: true,
      );
    }

    // Correct common OCR substitutions only on a clearly numeric phone line.
    final corrected = compact
        .replaceAll(RegExp('[Oo]'), '0')
        .replaceAll(RegExp('[Il]'), '1')
        .replaceAll('S', '5')
        .replaceAll('s', '5');
    final digits = corrected.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8 || digits.length > 15) return null;

    final startsWithPlus = corrected.startsWith('+');
    final startsWith00 = corrected.startsWith('00');
    if (startsWith00 && digits.length >= 10 && digits.length <= 15) {
      return _PhoneCandidate(
        value: '+${digits.substring(2)}',
        isMobile: false,
        isMasked: false,
      );
    }

    if (digits.length == 12 && digits.startsWith('91')) {
      final mobile = RegExp(r'^91[6-9]\d{9}$').hasMatch(digits);
      if (mobile) {
        return _PhoneCandidate(
          value: '+$digits',
          isMobile: true,
          isMasked: false,
        );
      }
    }

    if (digits.length == 10 && RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
      return _PhoneCandidate(value: digits, isMobile: true, isMasked: false);
    }

    if (digits.length == 11 && digits.startsWith('0')) {
      final mobile = RegExp(r'^0[6-9]\d{9}$').hasMatch(digits);
      return _PhoneCandidate(value: digits, isMobile: mobile, isMasked: false);
    }

    if (startsWithPlus && digits.length >= 8 && digits.length <= 15) {
      return _PhoneCandidate(
        value: '+$digits',
        isMobile: false,
        isMasked: false,
      );
    }

    return null;
  }

  List<String> _websitesIn(String text) {
    final values = <String>[];
    for (final match in _websitePattern.allMatches(text)) {
      final value = match.group(0)?.trim().replaceAll(RegExp(r'[.,;:]+$'), '');
      if (value != null && value.isNotEmpty) values.add(value);
    }
    return values;
  }

  bool _isAddressLine(String text) {
    if (_isAllCapsLogo(text) ||
        _companyMarkerPattern.hasMatch(text) ||
        _designationPattern.hasMatch(text) ||
        _emailPattern.hasMatch(text) ||
        _websitePattern.hasMatch(text) ||
        _taglinePattern.hasMatch(text) ||
        _productPattern.hasMatch(text)) {
      return false;
    }
    if (_pinPattern.hasMatch(text) || _addressCuePattern.hasMatch(text)) {
      return true;
    }
    final lower = text.toLowerCase();
    final hasLocation = _locationNames.any(
      (location) => RegExp(
        '\\b${RegExp.escape(location)}\\b',
        caseSensitive: false,
      ).hasMatch(lower),
    );
    return hasLocation && text.trim().split(RegExp(r'\s+')).length >= 2;
  }

  String _cleanAddressLine(String text) {
    var clean = text.trim();
    final leadingMapPin = RegExp(r'^[2-9Oo]\s+(.+)$').firstMatch(clean);
    if (leadingMapPin != null &&
        _addressCuePattern.hasMatch(leadingMapPin[1]!)) {
      clean = leadingMapPin[1]!;
    }
    return clean.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  _DesignationCandidate? _designationIn(String text) {
    final parenthetical = RegExp(r'\(([^)]*)\)').firstMatch(text);
    if (parenthetical != null) {
      final contents = parenthetical.group(1)!.trim();
      final parts = contents.split(',');
      final title = parts.first.trim();
      if (_designationPattern.hasMatch(title)) {
        return _DesignationCandidate(
          entryId: -1,
          text: _canonicalDesignation(title),
          organizationHint: parts.length > 1
              ? parts.skip(1).join(',').trim()
              : '',
        );
      }
    }

    final propLine = RegExp(
      r'^\s*prop\.?\s*(?:[-:–]\s*)?(.*)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (propLine != null) {
      return _DesignationCandidate(
        entryId: -1,
        text: 'Proprietor',
        organizationHint: '',
      );
    }

    final match = _designationPattern.firstMatch(text);
    if (match == null) return null;

    final phrase = text.trim();
    final colon = phrase.indexOf(':');
    final dash = phrase.indexOf(' - ');
    String title;
    if (colon >= 0) {
      title = phrase.substring(0, colon).trim();
    } else if (dash >= 0) {
      title = phrase.substring(0, dash).trim();
    } else {
      title = phrase;
    }
    return _DesignationCandidate(
      entryId: -1,
      text: _canonicalDesignation(title),
      organizationHint: '',
    );
  }

  String _canonicalDesignation(String value) {
    final clean = value.replaceAll(RegExp(r'^[\s(:]+|[\s),]+$'), '').trim();
    if (RegExp(r'^prop\.?$', caseSensitive: false).hasMatch(clean)) {
      return 'Proprietor';
    }
    return clean;
  }

  _DesignationCandidate? _chooseDesignation(
    List<_DesignationCandidate> candidates,
  ) {
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) {
      final aProp = a.text.toLowerCase() == 'proprietor' ? 1 : 0;
      final bProp = b.text.toLowerCase() == 'proprietor' ? 1 : 0;
      return bProp.compareTo(aProp);
    });
    return candidates.first;
  }

  _CompanyCandidate? _companyIn(_LineEntry entry) {
    final text = entry.text.trim();
    if (text.length < 3 ||
        _taglinePattern.hasMatch(text) ||
        _productPattern.hasMatch(text) ||
        _addressCuePattern.hasMatch(text)) {
      return null;
    }

    if (_companyMarkerPattern.hasMatch(text)) {
      return _CompanyCandidate(
        entryId: entry.id,
        text: _cleanField(text),
        confident: true,
        score: 100.0 + entry.line.height * 2 + text.length / 10,
      );
    }

    final fuzzy = _fuzzyCompanyMarkerScore(text);
    if (fuzzy >= 0.55) {
      return _CompanyCandidate(
        entryId: entry.id,
        text: _cleanField(text),
        confident: false,
        score: 45.0 + fuzzy * 10 + entry.line.height,
      );
    }
    return null;
  }

  double _fuzzyCompanyMarkerScore(String text) {
    final words = text.toLowerCase().split(RegExp(r'[^a-z0-9]+'));
    var best = 0.0;
    for (final word in words) {
      if (word.length < 7) continue;
      for (final marker in _companyMarkers) {
        final distance = _levenshtein(word, marker);
        final score =
            1.0 -
            distance /
                (word.length > marker.length ? word.length : marker.length);
        if (score > best) best = score;
      }
    }
    return best;
  }

  int _levenshtein(String a, String b) {
    final previous = List<int>.generate(b.length + 1, (index) => index);
    for (var i = 1; i <= a.length; i++) {
      var diagonal = previous[0];
      previous[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final old = previous[j];
        final substitution = diagonal + (a[i - 1] == b[j - 1] ? 0 : 1);
        final insertion = previous[j] + 1;
        final deletion = previous[j - 1] + 1;
        previous[j] = [
          substitution,
          insertion,
          deletion,
        ].reduce((x, y) => x < y ? x : y);
        diagonal = old;
      }
    }
    return previous[b.length];
  }

  _CompanyCandidate? _chooseCompany(List<_CompanyCandidate> candidates) {
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.first;
  }

  _LineEntry? _largestRemainingCompanyLine(
    List<_LineEntry> entries,
    Set<int> used,
    Set<int> companyLineIds,
    String personName,
  ) {
    final candidates = entries.where((entry) {
      final text = entry.text.trim();
      return !used.contains(entry.id) &&
          !companyLineIds.contains(entry.id) &&
          text.split(RegExp(r'\s+')).length >= 2 &&
          text.length >= 6 &&
          !_isAddressLine(text) &&
          !_designationPattern.hasMatch(text) &&
          !_emailPattern.hasMatch(text) &&
          !_websitePattern.hasMatch(text) &&
          !_taglinePattern.hasMatch(text) &&
          !_productPattern.hasMatch(text) &&
          !_departmentPattern.hasMatch(text) &&
          _normalizeComparable(text) != _normalizeComparable(personName) &&
          !_isAllCapsLogo(text);
    }).toList();
    candidates.sort((a, b) {
      final aScore = a.line.height * 3 + a.text.length;
      final bScore = b.line.height * 3 + b.text.length;
      return bScore.compareTo(aScore);
    });
    return candidates.firstOrNull;
  }

  bool _isPersonName(String text, String company) {
    final clean = text.trim();
    if (clean.isEmpty ||
        _emailPattern.hasMatch(clean) ||
        _websitePattern.hasMatch(clean) ||
        _phoneLabelPattern.hasMatch(clean) ||
        _companyMarkerPattern.hasMatch(clean) ||
        _designationPattern.hasMatch(clean) ||
        _taglinePattern.hasMatch(clean) ||
        _productPattern.hasMatch(clean)) {
      return false;
    }

    final words = clean
        .replaceAll(RegExp(r"[.,():'’]"), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.length < 2 || words.length > 4) return false;
    final normalizedWords = words.map((word) => word.toLowerCase()).toList();
    final start = _namePrefixes.contains(normalizedWords.first) ? 1 : 0;
    if (words.length - start < 2) return false;
    for (var index = start; index < words.length; index++) {
      if (!RegExp(
        r"^[A-Za-zÀ-ÖØ-öø-ÿ][A-Za-zÀ-ÖØ-öø-ÿ'-]*$",
      ).hasMatch(words[index])) {
        return false;
      }
    }
    if (_normalizeComparable(clean) == _normalizeComparable(company)) {
      return false;
    }
    return true;
  }

  bool _hasNamePrefix(String text) {
    final first = text
        .trim()
        .split(RegExp(r'\s+'))
        .first
        .replaceAll(RegExp(r'[^A-Za-z]'), '')
        .toLowerCase();
    return _namePrefixes.contains(first);
  }

  String? _nameAfterDesignation(String text) {
    final parentheticalOrganization = RegExp(r'\([^)]*,[^)]*\)').hasMatch(text);
    if (parentheticalOrganization) return null;

    final prop = RegExp(
      r'^\s*prop\.?\s*(?:[-:–]\s*)(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (prop != null && prop[1]!.trim().isNotEmpty) return prop[1]!.trim();

    final role = _designationPattern.firstMatch(text);
    if (role == null) return null;
    final tail = text
        .substring(role.end)
        .replaceFirst(RegExp(r'^\s*[-:–,]+\s*'), '')
        .trim();
    return tail.isEmpty ? null : tail;
  }

  bool _isAllCapsLogo(String text) {
    return !RegExp(r'\d').hasMatch(text) &&
        text == text.toUpperCase() &&
        RegExp(r'[A-Z]').hasMatch(text) &&
        text.trim().split(RegExp(r'\s+')).length <= 3;
  }

  String _removeMatches(String text, RegExp pattern) {
    return text.replaceAll(pattern, ' ');
  }

  String _removeKnownLabels(String text) {
    return text
        .replaceAll(
          RegExp(r'\b(?:email|e-mail|mail)\s*:?\s*', caseSensitive: false),
          '',
        )
        .replaceAll(_phoneLabelPattern, '')
        .trim();
  }

  String _cleanField(String text) {
    return text
        .trim()
        .replaceAll(RegExp(r'^[\s:;,.-]+|[\s:;,-]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  String _cleanNoteLine(String text) {
    return text
        .trim()
        .replaceAll(RegExp(r'^[\s:;,]+|[\s:;,]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  bool _isPunctuationGarbage(String text) {
    return !RegExp(r'[A-Za-z0-9]').hasMatch(text);
  }

  String _normalizeComparable(String text) {
    return text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  List<String> _unique(Iterable<String> values) {
    final seen = <String>{};
    return values
        .where((value) => value.isNotEmpty && seen.add(value))
        .toList();
  }

  List<_PhoneCandidate> _uniquePhoneCandidates(
    List<_PhoneCandidate> candidates,
  ) {
    final seen = <String>{};
    return candidates.where((candidate) => seen.add(candidate.value)).toList();
  }
}

class _LineEntry {
  const _LineEntry({required this.id, required this.line});

  final int id;
  final OcrLine line;

  String get text => line.text.trim();

  _LineEntry copyWith({String? text}) {
    return _LineEntry(
      id: id,
      line: OcrLine(
        text: text ?? line.text,
        top: line.top,
        left: line.left,
        width: line.width,
        height: line.height,
        imageIndex: line.imageIndex,
        imagePath: line.imagePath,
      ),
    );
  }
}

class _PhoneResult {
  const _PhoneResult(this.candidates);

  final List<_PhoneCandidate> candidates;
}

class _PhoneCandidate {
  const _PhoneCandidate({
    required this.value,
    required this.isMobile,
    required this.isMasked,
    this.entryId = -1,
  });

  final String value;
  final bool isMobile;
  final bool isMasked;
  final int entryId;

  _PhoneCandidate copyWith({int? entryId}) => _PhoneCandidate(
    value: value,
    isMobile: isMobile,
    isMasked: isMasked,
    entryId: entryId ?? this.entryId,
  );
}

class _DesignationCandidate {
  const _DesignationCandidate({
    required this.entryId,
    required this.text,
    required this.organizationHint,
  });

  final int entryId;
  final String text;
  final String organizationHint;

  _DesignationCandidate copyWith({int? entryId}) => _DesignationCandidate(
    entryId: entryId ?? this.entryId,
    text: text,
    organizationHint: organizationHint,
  );
}

class _CompanyCandidate {
  const _CompanyCandidate({
    required this.entryId,
    required this.text,
    required this.confident,
    required this.score,
  });

  final int entryId;
  final String text;
  final bool confident;
  final double score;
}

class _NameCandidate {
  const _NameCandidate({
    required this.entryId,
    required this.text,
    required this.score,
  });

  final int entryId;
  final String text;
  final double score;
}
