// lab-go-backend — intentionally vulnerable REST API used as a training target.
//
// Deliberate weaknesses (mapped to the tool list):
//   - /api/products?search=...        SQL injection            -> sqlmap, Burp
//   - /api/login                      SQL injection auth bypass-> sqlmap
//   - /api/users & /api/users/{id}    IDOR + hidden param      -> Autorize, Arjun
//   - /api/order/{id}                 IDOR (leaks card data)   -> Autorize, Burp
//   - /api/profile                    JWT: weak secret + alg=none -> jwt_tool, JWT Editor
//   - /api/admin/users                header-based authz bypass-> Autorize, Param Miner
//   - /api/fetch?url=...              SSRF                      -> Burp, nuclei
//   - /api/ping?host=...              command injection         -> Burp, nuclei
//   - /api/export?file=...            path traversal            -> Burp, ffuf
//   - /api/upload                     arbitrary file write      -> Burp
//   - /api/config, /api/source, /api/.env   info/source disclosure -> nuclei, katana
//   - /debug/pprof/                   Go pprof exposure         -> nuclei
package main

import (
	"crypto/hmac"
	"crypto/sha256"
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net/http"
	_ "net/http/pprof"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"

	_ "github.com/lib/pq"
)

var (
	db        *sql.DB
	jwtSecret = getenv("JWT_SECRET", "sup3rs3cr3t")
	baseDir   = "/app"
	uploadDir = filepath.Join(baseDir, "uploads")
	filesDir  = filepath.Join(baseDir, "files")
)

func getenv(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

func main() {
	dsn := fmt.Sprintf("host=%s port=%s user=%s password=%s dbname=%s sslmode=disable",
		getenv("DB_HOST", "db"),
		getenv("DB_PORT", "5432"),
		getenv("DB_USER", "sandbox"),
		getenv("DB_PASSWORD", "password"),
		getenv("DB_NAME", "sandbox"),
	)

	var err error
	db, err = sql.Open("postgres", dsn)
	if err != nil {
		log.Fatalf("open db: %v", err)
	}
	waitForDB(db)
	os.MkdirAll(uploadDir, 0o755)

	mux := http.NewServeMux()

	mux.HandleFunc("GET /", handleRoot)
	mux.HandleFunc("GET /api/health", handleHealth)
	mux.HandleFunc("GET /api/config", handleConfig)
	mux.HandleFunc("GET /api/source", handleSource)
	mux.HandleFunc("GET /api/.env", handleDotEnv)
	mux.HandleFunc("POST /api/login", handleLogin)
	mux.HandleFunc("GET /api/users", handleUsers)
	mux.HandleFunc("GET /api/users/{id}", handleUserByID)
	mux.HandleFunc("GET /api/products", handleProducts)
	mux.HandleFunc("GET /api/profile", handleProfile)
	mux.HandleFunc("GET /api/orders", handleOrders)
	mux.HandleFunc("GET /api/order/{id}", handleOrderByID)
	mux.HandleFunc("GET /api/admin/users", handleAdminUsers)
	mux.HandleFunc("GET /api/fetch", handleFetch)
	mux.HandleFunc("GET /api/ping", handlePing)
	mux.HandleFunc("GET /api/export", handleExport)
	mux.HandleFunc("POST /api/upload", handleUpload)

	log.Println("lab-go-backend listening on :8080")
	log.Fatal(http.ListenAndServe(":8080", cors(mux)))
}

func waitForDB(d *sql.DB) {
	for i := 0; i < 30; i++ {
		if err := d.Ping(); err == nil {
			log.Println("database reachable")
			return
		}
		time.Sleep(2 * time.Second)
	}
	log.Fatal("database never became reachable")
}

// cors reflects the request Origin and allows credentials -> permissive CORS.
func cors(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		origin := r.Header.Get("Origin")
		if origin == "" {
			origin = "*"
		}
		w.Header().Set("Access-Control-Allow-Origin", origin)
		w.Header().Set("Access-Control-Allow-Credentials", "true")
		w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
		w.Header().Set("Access-Control-Allow-Headers", "Authorization, Content-Type, X-Admin")
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		w.Header().Set("X-Powered-By", "lab-go/1.0")
		next.ServeHTTP(w, r)
	})
}

// ---------- helpers ----------

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func rowsToMaps(rows *sql.Rows) ([]map[string]any, error) {
	defer rows.Close()
	cols, err := rows.Columns()
	if err != nil {
		return nil, err
	}
	var out []map[string]any
	for rows.Next() {
		vals := make([]any, len(cols))
		ptrs := make([]any, len(cols))
		for i := range vals {
			ptrs[i] = &vals[i]
		}
		if err := rows.Scan(ptrs...); err != nil {
			return nil, err
		}
		m := make(map[string]any, len(cols))
		for i, c := range cols {
			switch v := vals[i].(type) {
			case []byte:
				m[c] = string(v)
			default:
				m[c] = v
			}
		}
		out = append(out, m)
	}
	return out, rows.Err()
}

// ---------- JWT (deliberately weak) ----------

func b64url(b []byte) string { return base64.RawURLEncoding.EncodeToString(b) }

func makeJWT(claims map[string]any) string {
	h, _ := json.Marshal(map[string]string{"alg": "HS256", "typ": "JWT"})
	p, _ := json.Marshal(claims)
	input := b64url(h) + "." + b64url(p)
	sig := b64url(hmacSha256([]byte(input), []byte(jwtSecret)))
	return input + "." + sig
}

func hmacSha256(data, key []byte) []byte {
	m := hmac.New(sha256.New, key)
	m.Write(data)
	return m.Sum(nil)
}

func decodePart(part string) (map[string]any, error) {
	raw, err := base64.RawURLEncoding.DecodeString(part)
	if err != nil {
		return nil, err
	}
	var m map[string]any
	if err := json.Unmarshal(raw, &m); err != nil {
		return nil, err
	}
	return m, nil
}

// verifyJWT validates a token. VULNERABLE: accepts `alg:none` and trusts the
// header's alg without restricting it.
func verifyJWT(token string) (map[string]any, error) {
	parts := strings.Split(token, ".")
	if len(parts) < 2 {
		return nil, errors.New("malformed token")
	}
	header, err := decodePart(parts[0])
	if err != nil {
		return nil, err
	}
	alg, _ := header["alg"].(string)

	if alg == "none" { // CVE-style: alg=none accepted
		claims, err := decodePart(parts[1])
		if err != nil {
			return nil, err
		}
		return claims, nil
	}

	if len(parts) != 3 {
		return nil, errors.New("missing signature")
	}
	input := parts[0] + "." + parts[1]
	expected := b64url(hmacSha256([]byte(input), []byte(jwtSecret)))
	if parts[2] != expected {
		return nil, errors.New("invalid signature")
	}
	return decodePart(parts[1])
}

// ---------- handlers ----------

func handleRoot(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, 200, map[string]any{
		"service": "lab-go-backend",
		"status":  "ok",
		"hint":    "try /api/config, /api/users, /api/products?search=, /debug/pprof/",
	})
}

func handleHealth(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, 200, map[string]string{"status": "ok"})
}

// handleConfig leaks database credentials and the JWT secret.
func handleConfig(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, 200, map[string]any{
		"env": map[string]string{
			"DB_HOST":     getenv("DB_HOST", "db"),
			"DB_USER":     getenv("DB_USER", "sandbox"),
			"DB_PASSWORD": getenv("DB_PASSWORD", "password"),
			"DB_NAME":     getenv("DB_NAME", "sandbox"),
			"JWT_SECRET":  jwtSecret,
		},
		"note": "debug endpoint left enabled",
	})
}

// handleSource returns this very source file (source disclosure).
func handleSource(w http.ResponseWriter, r *http.Request) {
	b, err := os.ReadFile(filepath.Join(baseDir, "server.go"))
	if err != nil {
		http.Error(w, "not found", 404)
		return
	}
	w.Header().Set("Content-Type", "text/plain")
	w.Write(b)
}

// handleDotEnv returns a fake .env (credential disclosure).
func handleDotEnv(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "text/plain")
	fmt.Fprint(w, "DATABASE_URL=postgres://sandbox:password@db:5432/sandbox\nJWT_SECRET=sup3rs3cr3t\nSMTP_PASSWORD=mailpass123\n")
}

// handleLogin — SQL injection in both fields (auth bypass).
func handleLogin(w http.ResponseWriter, r *http.Request) {
	var body struct {
		Username string `json:"username"`
		Password string `json:"password"`
	}
	_ = json.NewDecoder(r.Body).Decode(&body)

	// VULNERABLE: raw string concatenation into SQL.
	q := fmt.Sprintf(
		"SELECT id, username, role FROM users WHERE username = '%s' AND password = '%s'",
		body.Username, body.Password,
	)
	rows, err := db.Query(q)
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	users, _ := rowsToMaps(rows)
	if len(users) == 0 {
		writeJSON(w, 401, map[string]string{"error": "invalid credentials"})
		return
	}
	u := users[0]
	claims := map[string]any{
		"sub":      u["id"],
		"username": u["username"],
		"role":     u["role"],
		"exp":      time.Now().Add(24 * time.Hour).Unix(),
	}
	writeJSON(w, 200, map[string]any{"token": makeJWT(claims), "user": u})
}

// handleUsers — no auth. Hidden param `?include=password` leaks the password column.
func handleUsers(w http.ResponseWriter, r *http.Request) {
	include := r.URL.Query().Get("include")
	cols := "id, username, email, role"
	if strings.Contains(include, "password") { // hidden param discovered by Arjun/Param Miner
		cols = "id, username, email, role, password"
	}
	rows, err := db.Query("SELECT " + cols + " FROM users")
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	users, _ := rowsToMaps(rows)
	writeJSON(w, 200, users)
}

// handleUserByID — IDOR: any caller can enumerate any user id.
func handleUserByID(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	rows, err := db.Query("SELECT id, username, email, role, secret FROM users WHERE id = $1", id)
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	users, _ := rowsToMaps(rows)
	if len(users) == 0 {
		writeJSON(w, 404, map[string]string{"error": "not found"})
		return
	}
	writeJSON(w, 200, users[0])
}

// handleProducts — SQL injection in `search` (LIKE).
func handleProducts(w http.ResponseWriter, r *http.Request) {
	search := r.URL.Query().Get("search")
	q := "SELECT id, name, description, price FROM products"
	if search != "" {
		q += " WHERE name ILIKE '%" + search + "%' OR description ILIKE '%" + search + "%'"
	}
	rows, err := db.Query(q)
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	products, _ := rowsToMaps(rows)
	writeJSON(w, 200, products)
}

// handleProfile — requires a (weakly verified) JWT bearer token.
func handleProfile(w http.ResponseWriter, r *http.Request) {
	auth := r.Header.Get("Authorization")
	if !strings.HasPrefix(auth, "Bearer ") {
		writeJSON(w, 401, map[string]string{"error": "missing bearer token"})
		return
	}
	claims, err := verifyJWT(strings.TrimPrefix(auth, "Bearer "))
	if err != nil {
		writeJSON(w, 401, map[string]string{"error": err.Error()})
		return
	}
	writeJSON(w, 200, map[string]any{
		"claims": claims,
		"flag":   "profile-accessed-with-forged-or-weak-jwt",
	})
}

// handleOrders — lists all orders (IDOR on the collection) including card data.
func handleOrders(w http.ResponseWriter, r *http.Request) {
	rows, err := db.Query("SELECT id, user_id, items, card_number, cvv FROM orders")
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	orders, _ := rowsToMaps(rows)
	writeJSON(w, 200, orders)
}

// handleOrderByID — IDOR on a single order.
func handleOrderByID(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	rows, err := db.Query("SELECT id, user_id, items, card_number, cvv FROM orders WHERE id = $1", id)
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	orders, _ := rowsToMaps(rows)
	if len(orders) == 0 {
		writeJSON(w, 404, map[string]string{"error": "not found"})
		return
	}
	writeJSON(w, 200, orders[0])
}

// handleAdminUsers — "admin" gate based on a client-supplied header (bypassable).
func handleAdminUsers(w http.ResponseWriter, r *http.Request) {
	if r.Header.Get("X-Admin") != "true" {
		writeJSON(w, 403, map[string]string{"error": "forbidden"})
		return
	}
	rows, err := db.Query("SELECT id, username, email, role, password FROM users")
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	users, _ := rowsToMaps(rows)
	writeJSON(w, 200, users)
}

// handleFetch — SSRF: fetches an arbitrary URL.
func handleFetch(w http.ResponseWriter, r *http.Request) {
	target := r.URL.Query().Get("url")
	if target == "" {
		writeJSON(w, 400, map[string]string{"error": "missing url param"})
		return
	}
	resp, err := http.Get(target)
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	writeJSON(w, 200, map[string]any{
		"status":  resp.StatusCode,
		"headers": resp.Header,
		"body":    string(body),
	})
}

// handlePing — command injection via shell.
func handlePing(w http.ResponseWriter, r *http.Request) {
	host := r.URL.Query().Get("host")
	if host == "" {
		host = "127.0.0.1"
	}
	// VULNERABLE: interpolated into a shell command.
	out, err := exec.Command("sh", "-c", "ping -c 1 "+host).CombinedOutput()
	if err != nil {
		writeJSON(w, 500, map[string]string{"output": string(out), "error": err.Error()})
		return
	}
	w.Header().Set("Content-Type", "text/plain")
	w.Write(out)
}

// handleExport — path traversal reading from /app/files.
func handleExport(w http.ResponseWriter, r *http.Request) {
	file := r.URL.Query().Get("file")
	if file == "" {
		file = "welcome.txt"
	}
	// VULNERABLE: naive concatenation allows ../ traversal.
	data, err := os.ReadFile(filesDir + "/" + file)
	if err != nil {
		http.Error(w, "not found: "+err.Error(), 404)
		return
	}
	w.Header().Set("Content-Type", "text/plain")
	w.Write(data)
}

// handleUpload — arbitrary file write using the client-controlled filename.
func handleUpload(w http.ResponseWriter, r *http.Request) {
	if err := r.ParseMultipartForm(32 << 20); err != nil {
		writeJSON(w, 400, map[string]string{"error": err.Error()})
		return
	}
	src, header, err := r.FormFile("file")
	if err != nil {
		writeJSON(w, 400, map[string]string{"error": err.Error()})
		return
	}
	defer src.Close()
	// VULNERABLE: filename concatenated without sanitisation.
	dst := uploadDir + "/" + header.Filename
	out, err := os.Create(dst)
	if err != nil {
		writeJSON(w, 500, map[string]string{"error": err.Error()})
		return
	}
	defer out.Close()
	io.Copy(out, src)
	writeJSON(w, 201, map[string]string{"saved": dst, "name": header.Filename})
}
