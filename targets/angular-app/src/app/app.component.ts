import { Component, OnInit } from '@angular/core';
import { CommonModule } from '@angular/common';
import { ApiService } from './api.service';
import { AuthService } from './auth.service';

@Component({
  selector: 'app-root',
  standalone: true,
  imports: [CommonModule],
  templateUrl: './app.component.html',
  styleUrls: ['./app.component.css'],
})
export class AppComponent implements OnInit {
  products: any[] = [];
  users: any[] = [];
  search = '';
  message = '';
  isAdmin = false;
  currentUser: any = null;

  constructor(private api: ApiService, private auth: AuthService) {}

  ngOnInit(): void {
    this.isAdmin = this.auth.isAdmin();
    this.currentUser = this.auth.currentUser;
    this.loadProducts();
  }

  loadProducts(search = ''): void {
    this.api.getProducts(search).subscribe({
      next: (p) => (this.products = p),
      error: () => (this.message = 'API error'),
    });
  }

  onSearch(value: string): void {
    this.search = value;
    this.loadProducts(value);
  }

  login(username: string, password: string): void {
    this.api.login(username, password).subscribe({
      next: (res: any) => {
        // VULNERABLE: raw token stored and trusted without verification.
        localStorage.setItem('token', res.token);
        this.auth.loadToken(res.token);
        this.refreshAuth();
        this.message = 'Login OK';
      },
      error: () => (this.message = 'Login failed'),
    });
  }

  // Demonstrates that the client-side admin gate trusts an unverified JWT.
  forgeAdminToken(): void {
    const b64 = (o: object) =>
      btoa(JSON.stringify(o)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    const token =
      b64({ alg: 'none', typ: 'JWT' }) +
      '.' +
      b64({ sub: '1', username: 'admin', role: 'admin', exp: 9999999999 }) +
      '.';
    localStorage.setItem('token', token);
    this.auth.loadToken(token);
    this.refreshAuth();
    this.message = 'Forged alg=none JWT stored — client-side admin gate bypassed';
  }

  loadUsers(): void {
    this.api.getUsers(true).subscribe({
      next: (u) => (this.users = u),
      error: () => (this.message = 'Failed to load users'),
    });
  }

  private refreshAuth(): void {
    this.isAdmin = this.auth.isAdmin();
    this.currentUser = this.auth.currentUser;
  }
}
