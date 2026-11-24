// Deliberately committed secrets — flagged by Semgrep (generic.secrets.*) and
// visible in the built bundle + source maps (source-map-explorer).
export const SECRETS = {
  apiKey: 'AKIAIOSFODNN7EXAMPLE',
  awsSecret: 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY',
  jwtSecret: 'sup3rs3cr3t',
  keycloakClientSecret: 'weak-secret',
  adminPassword: 'admin123',
  dbUrl: 'postgres://sandbox:password@db:5432/sandbox',
  smtpPassword: 'mailpass123',
};
