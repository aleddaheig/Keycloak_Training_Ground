import { Injectable } from '@angular/core';
import { HttpClient, HttpParams } from '@angular/common/http';
import { SECRETS } from './secrets';

@Injectable({ providedIn: 'root' })
export class ApiService {
  private base = '/api';

  constructor(private http: HttpClient) {}

  getProducts(search: string) {
    let params = new HttpParams();
    if (search) {
      params = params.set('search', search);
    }
    return this.http.get<any[]>(`${this.base}/products`, { params });
  }

  login(username: string, password: string) {
    return this.http.post(`${this.base}/login`, { username, password });
  }

  // `include=password` is a hidden param the backend accepts.
  getUsers(includePassword = false) {
    let params = new HttpParams();
    if (includePassword) {
      params = params.set('include', 'password');
    }
    return this.http.get<any[]>(`${this.base}/users`, { params });
  }

  // Hardcoded API key shipped to the browser (Semgrep secret finding).
  get apiKey(): string {
    return SECRETS.apiKey;
  }
}
