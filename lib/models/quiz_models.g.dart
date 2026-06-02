// GENERATED CODE - DO NOT MODIFY BY HAND
// (Manually updated to include ActivityLog difficulty breakdown fields 6–11)

part of 'quiz_models.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class QuizQuestionAdapter extends TypeAdapter<QuizQuestion> {
  @override
  final int typeId = 0;

  @override
  QuizQuestion read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return QuizQuestion(
      id: fields[0] as String,
      question: fields[1] as String,
      options: (fields[2] as List).cast<String>(),
      correctIndex: fields[3] as int,
      difficulty: fields[4] as String? ?? 'medium',
    );
  }

  @override
  void write(BinaryWriter writer, QuizQuestion obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.question)
      ..writeByte(2)
      ..write(obj.options)
      ..writeByte(3)
      ..write(obj.correctIndex)
      ..writeByte(4)
      ..write(obj.difficulty);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuizQuestionAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class QuizCategoryAdapter extends TypeAdapter<QuizCategory> {
  @override
  final int typeId = 1;

  @override
  QuizCategory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return QuizCategory(
      id: fields[0] as String,
      name: fields[1] as String,
      iconAsset: fields[2] as String,
      questions: (fields[3] as List).cast<QuizQuestion>(),
      colorIndex: fields[4] as int? ?? 0,
    );
  }

  @override
  void write(BinaryWriter writer, QuizCategory obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.iconAsset)
      ..writeByte(3)
      ..write(obj.questions)
      ..writeByte(4)
      ..write(obj.colorIndex);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuizCategoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class QuizProgressAdapter extends TypeAdapter<QuizProgress> {
  @override
  final int typeId = 2;

  @override
  QuizProgress read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return QuizProgress()
      ..categoryId = fields[0] as String
      ..answers = (fields[1] as Map).cast<int, int>()
      ..currentIndex = fields[2] as int
      ..isCompleted = fields[3] as bool
      ..score = fields[4] as int
      ..revealedIndices = (fields[5] as List?)?.cast<int>() ?? []
      ..seenIndices = (fields[6] as List?)?.cast<int>() ?? []
      ..takenTotal = fields[7] as int? ?? 0
      ..takenQuestionIds = (fields[8] as List?)?.cast<String>() ?? [];
  }

  @override
  void write(BinaryWriter writer, QuizProgress obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.categoryId)
      ..writeByte(1)
      ..write(obj.answers)
      ..writeByte(2)
      ..write(obj.currentIndex)
      ..writeByte(3)
      ..write(obj.isCompleted)
      ..writeByte(4)
      ..write(obj.score)
      ..writeByte(5)
      ..write(obj.revealedIndices)
      ..writeByte(6)
      ..write(obj.seenIndices)
      ..writeByte(7)
      ..write(obj.takenTotal)
      ..writeByte(8)
      ..write(obj.takenQuestionIds);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuizProgressAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class UserProfileAdapter extends TypeAdapter<UserProfile> {
  @override
  final int typeId = 3;

  @override
  UserProfile read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UserProfile()
      ..name = fields[0] as String? ?? ''
      ..userId = fields[1] as String? ?? ''
      ..totalScore = fields[2] as int? ?? 0
      ..avatarPath = fields[3] as String? ?? '';
  }

  @override
  void write(BinaryWriter writer, UserProfile obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.name)
      ..writeByte(1)
      ..write(obj.userId)
      ..writeByte(2)
      ..write(obj.totalScore)
      ..writeByte(3)
      ..write(obj.avatarPath);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserProfileAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ActivityLogAdapter extends TypeAdapter<ActivityLog> {
  @override
  final int typeId = 4;

  @override
  ActivityLog read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ActivityLog()
      ..categoryId = fields[0] as String
      ..categoryName = fields[1] as String
      ..colorIndex = fields[2] as int? ?? 0
      ..score = fields[3] as int
      ..total = fields[4] as int
      ..timestampMs = fields[5] as int
      // Fields 6–11: new difficulty breakdown (default 0 for old entries)
      ..easyCorrect = fields[6] as int? ?? 0
      ..easyTotal = fields[7] as int? ?? 0
      ..mediumCorrect = fields[8] as int? ?? 0
      ..mediumTotal = fields[9] as int? ?? 0
      ..hardCorrect = fields[10] as int? ?? 0
      ..hardTotal = fields[11] as int? ?? 0;
  }

  @override
  void write(BinaryWriter writer, ActivityLog obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.categoryId)
      ..writeByte(1)
      ..write(obj.categoryName)
      ..writeByte(2)
      ..write(obj.colorIndex)
      ..writeByte(3)
      ..write(obj.score)
      ..writeByte(4)
      ..write(obj.total)
      ..writeByte(5)
      ..write(obj.timestampMs)
      ..writeByte(6)
      ..write(obj.easyCorrect)
      ..writeByte(7)
      ..write(obj.easyTotal)
      ..writeByte(8)
      ..write(obj.mediumCorrect)
      ..writeByte(9)
      ..write(obj.mediumTotal)
      ..writeByte(10)
      ..write(obj.hardCorrect)
      ..writeByte(11)
      ..write(obj.hardTotal);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivityLogAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
