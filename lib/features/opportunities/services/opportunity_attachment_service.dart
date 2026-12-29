import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads attachment metadata and creates short-lived links for stored files.
class OpportunityAttachmentService {
  OpportunityAttachmentService({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  static const String storageBucket = String.fromEnvironment(
    'SUPABASE_ATTACHMENTS_BUCKET',
    defaultValue: 'opportunity-attachments',
  );

  static const int _signedUrlLifetimeSeconds = 600;

  final SupabaseClient _supabase;

  Future<List<Map<String, dynamic>>> getAttachmentsForOpportunity(
    int opportunityId,
  ) async {
    final opportunity = await _supabase
        .from('opportunities')
        .select('source_email_id, attachment_id')
        .eq('opportunity_id', opportunityId)
        .maybeSingle();

    if (opportunity == null) return [];

    final rows = <Map<String, dynamic>>[];
    final sourceEmailId = opportunity['source_email_id'];

    if (sourceEmailId != null) {
      final response = await _supabase
          .from('attachments')
          .select(
            'attachment_id, source_email_id, file_name, file_type, storage_path',
          )
          .eq('source_email_id', sourceEmailId)
          .order('file_name');

      rows.addAll(
        (response as List).map((row) => Map<String, dynamic>.from(row as Map)),
      );
    }

    final attachmentId = opportunity['attachment_id'];
    if (attachmentId != null &&
        !rows.any(
          (row) => row['attachment_id'].toString() == attachmentId.toString(),
        )) {
      final response = await _supabase
          .from('attachments')
          .select(
            'attachment_id, source_email_id, file_name, file_type, storage_path',
          )
          .eq('attachment_id', attachmentId)
          .maybeSingle();

      if (response != null) {
        rows.add(Map<String, dynamic>.from(response));
      }
    }

    return rows;
  }

  Future<Uri> createOpenUri(String storagePath, {String? fileName}) async {
    var objectPath = storagePath.trim();
    if (objectPath.isEmpty) {
      throw const FormatException('The attachment has no storage path.');
    }

    // Some ingestion code stores "bucket/object/path" in storage_path rather
    // than the object key alone. Supabase's Storage API expects only the key.
    final bucketPrefix = '$storageBucket/';
    if (objectPath.startsWith(bucketPrefix)) {
      objectPath = objectPath.substring(bucketPrefix.length);
    }

    final safeFileName = fileName
        ?.replaceAll(RegExp(r'[\r\n]'), '')
        .split(RegExp(r'[/\\]'))
        .last
        .trim();
    final signedUrl = await _supabase.storage
        .from(storageBucket)
        .createSignedUrl(
          objectPath,
          _signedUrlLifetimeSeconds,
          download: safeFileName == null || safeFileName.isEmpty
              ? DownloadBehavior.withOriginalName
              : DownloadBehavior.named(safeFileName),
        );
    final uri = Uri.tryParse(signedUrl);

    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw const FormatException('Supabase returned an invalid file link.');
    }

    return uri;
  }
}
