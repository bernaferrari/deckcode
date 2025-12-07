class SafetyGuard {
  // Tools that always require approval
  static const Set<String> _dangerousTools = {
    'run_command',
    'write_file',
    // 'replace_in_file', // once implemented
  };

  bool requiresApproval(String toolName, Map<String, dynamic> args) {
    if (_dangerousTools.contains(toolName)) {
      return true;
    }
    // Logic for conditional approval could go here (e.g. read_file is safe, but maybe restrict paths?)
    return false;
  }
}
