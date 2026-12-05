class ServiceDefinition {
  const ServiceDefinition({
    required this.name,
    required this.primaryDomain,
    required this.category,
    required this.domains,
  });

  final String name;
  final String primaryDomain;
  final String category;
  final List<String> domains;
}
