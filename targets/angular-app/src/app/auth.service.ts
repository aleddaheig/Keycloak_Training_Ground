import { Injectable } from '@angular/core';
import { SECRETS } from './secrets';

@Injectable({ providedIn: 'root' })
export class AuthService {
  private token: string | null = null;
  private payload: any = null;

  constructor() {
    const t = localStorage.getItem('token');
    if (t) {
      this.loadToken(t);
    }
  }

  loadToken(token: string): void {
    this.token = token;
    // VULNERABLE: decodes the JWT without verifying its signature (client-side trust).
    const body = token.split('.')[1] ?? '';
    const pad = body.length % 4 === 0 ? '' : '='.repeat(4 - (body.length % 4));
    this.payload = JSON.parse(atob(body.replace(/-/g, '+').replace(/_/g, '/') + pad));
  }

  isAdmin(): boolean {
    // VULNERABLE: role comes from an unverified, client-controlled JWT.
    return this.payload?.role === 'admin';
  }

  get currentUser(): any {
    return this.payload;
  }

  // VULNERABLE: OIDC client secret shipped to the browser.
  get oidcConfig() {
    return {
      issuer: 'http://localhost:8081/realms/lab',
      clientId: 'spa-app',
      clientSecret: SECRETS.keycloakClientSecret,
    };
  }
}
