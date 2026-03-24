import 'package:drift/drift.dart';
import 'package:task_manager_app/features/calendar/data/local/database_connection_native.dart'
    if (dart.library.js_interop) 'package:task_manager_app/features/calendar/data/local/database_connection_web.dart'
    as impl;

LazyDatabase openDatabaseConnection() => impl.openDatabaseConnection();
