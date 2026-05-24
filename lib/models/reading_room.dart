class ReadingRoom {
  final String id;
  final String name;
  final int totalSeats;
  final int availableSeats;

  const ReadingRoom({
    required this.id,
    required this.name,
    required this.totalSeats,
    required this.availableSeats,
  });

  int get reservedSeats => totalSeats - availableSeats;
  double get occupancyRatio => totalSeats > 0 ? reservedSeats / totalSeats : 0.0;

  ReadingRoom copyWith({int? availableSeats}) => ReadingRoom(
        id: id,
        name: name,
        totalSeats: totalSeats,
        availableSeats: availableSeats ?? this.availableSeats,
      );
}
