/// A key that is equal for the very same object alone. For what tells whether something drawn is still good: two tile maps
/// compared by value are gone through change by change, which costs more than looking at the drawing again.
class ByIdentity {
  const ByIdentity(this.of);

  final Object of;

  @override
  bool operator ==(Object other) => other is ByIdentity && identical(other.of, of);

  @override
  int get hashCode => identityHashCode(of);
}
