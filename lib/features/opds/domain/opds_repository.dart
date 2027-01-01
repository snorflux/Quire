import 'dart:io';

import 'opds_entry.dart';

abstract interface class OpdsRepository {
  Stream<List<OpdsCatalog>> watchCatalogs();
  Future<void> saveCatalog(OpdsCatalog catalog);
  Future<void> deleteCatalog(String id);

  Future<OpdsFeed> fetchFeed(Uri url, {String? username, String? password});
  Future<OpdsFeed> searchFeed(
    String searchTemplateHref,
    String query, {
    String? username,
    String? password,
  });
  Future<File> downloadPublication(
    OpdsAcquisitionLink link, {
    required Directory destinationDir,
    String? username,
    String? password,
  });
}
