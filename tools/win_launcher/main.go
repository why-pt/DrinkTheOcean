// DrinkTheOceanLauncher is a standalone, unprivileged Windows launcher.
// The shipped development build is deliberately offline: a publisher must pin
// its real HTTPS origin, public key and base sequence in a trusted build.
package main

import (
	"bytes"
	"crypto/ed25519"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
)

var feedURL, publisherKey string // set with -ldflags -X; public values only
var bundledSequence = "0"

const gameEXE = "DrinkTheOcean.exe"
const gamePCK = "DrinkTheOcean.pck"
const signedFile = "release-envelope.json"
const maxManifest = 32768
const maxPack = 1536 << 20
const maxEXE = 384 << 20
const identity = "NageEES/EVREI2.0:efim:windows-x86_64:preview"

var hexHash = regexp.MustCompile("^[0-9a-f]{64}$")
var versionText = regexp.MustCompile(`^v[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}(-[a-z][a-z0-9]{0,15}\.[0-9]{1,7})?$`)

type asset struct {
	Name  string `json:"name"`
	Bytes int64  `json:"bytes"`
	SHA   string `json:"sha256"`
}
type release struct {
	Format   int     `json:"format"`
	Product  string  `json:"product"`
	Sequence int64   `json:"sequence"`
	Version  string  `json:"version"`
	Expires  string  `json:"expires_utc"`
	Files    []asset `json:"files"`
}
type envelope struct {
	Payload   []byte `json:"payload"` // Go JSON uses base64, preserving exact signed bytes.
	Signature []byte `json:"signature"`
}

func strict(raw []byte, v any) error {
	d := json.NewDecoder(bytes.NewReader(raw))
	d.DisallowUnknownFields()
	if err := d.Decode(v); err != nil {
		return err
	}
	var trailing any
	if d.Decode(&trailing) != io.EOF {
		return errors.New("лишние данные JSON")
	}
	return nil
}
func decodeRelease(raw []byte, pk ed25519.PublicKey, now time.Time, online bool) (release, error) {
	var m release
	var e envelope
	if len(raw) > maxManifest || len(pk) != ed25519.PublicKeySize {
		return m, errors.New("нет действительного ключа или повреждён манифест")
	}
	if err := strict(raw, &e); err != nil {
		return m, err
	}
	if !ed25519.Verify(pk, e.Payload, e.Signature) {
		return m, errors.New("подпись издателя не подтверждена")
	}
	if err := strict(e.Payload, &m); err != nil {
		return m, err
	}
	if m.Format != 1 || m.Product != identity || m.Sequence <= 0 || m.Sequence > 999999999 || !versionText.MatchString(m.Version) {
		return m, errors.New("манифест другого продукта, канала или формата")
	}
	expiry, err := time.Parse(time.RFC3339, m.Expires)
	if err != nil || (online && !expiry.After(now)) {
		return m, errors.New("манифест обновления устарел")
	}
	seen := map[string]bool{}
	for _, f := range m.Files {
		var limit int64
		switch f.Name {
		case gameEXE:
			limit = maxEXE
		case gamePCK:
			limit = maxPack
		case "Start_With_Log.cmd":
			limit = 64 << 10
		default:
			return m, errors.New("недопустимое имя файла в обновлении")
		}
		if seen[f.Name] || f.Bytes < 1 || f.Bytes > limit || !hexHash.MatchString(f.SHA) {
			return m, errors.New("ошибка размера, имени или контрольной суммы")
		}
		seen[f.Name] = true
	}
	if !seen[gameEXE] || !seen[gamePCK] {
		return m, errors.New("отсутствует пара EXE/PCK")
	}
	return m, nil
}

type source struct {
	base   string
	client *http.Client
}

func newSource(base string, client *http.Client) (source, error) {
	u, err := url.Parse(base)
	if err != nil || u.Scheme != "https" || u.Host == "" || u.User != nil || u.RawQuery != "" || u.Fragment != "" || u.RawPath != "" || strings.Contains(u.Path, "..") || strings.Contains(u.Path, "//") {
		return source{}, errors.New("доверенный адрес обновлений не настроен")
	}
	cp := *client
	cp.CheckRedirect = func(*http.Request, []*http.Request) error {
		return errors.New("переадресации фида отключены")
	}
	if cp.Timeout == 0 {
		cp.Timeout = 8 * time.Minute
	}
	return source{strings.TrimRight(base, "/"), &cp}, nil
}
func (s source) get(rel string) (io.ReadCloser, error) {
	// Both callers supply protocol constants, never a URL from a manifest.
	req, err := http.NewRequest("GET", s.base+"/"+rel, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("Accept-Encoding", "identity")
	resp, err := s.client.Do(req)
	if err != nil {
		return nil, err
	}
	if resp.StatusCode != 200 || (resp.Header.Get("Content-Encoding") != "" && resp.Header.Get("Content-Encoding") != "identity") {
		resp.Body.Close()
		return nil, fmt.Errorf("сервер обновлений: HTTP %d или неподходящая кодировка", resp.StatusCode)
	}
	return resp.Body, nil
}
func bounded(r io.Reader, n int64) ([]byte, error) {
	data, err := io.ReadAll(io.LimitReader(r, n+1))
	if int64(len(data)) > n {
		return nil, errors.New("файл превышает лимит")
	}
	return data, err
}
func (s source) latest() ([]byte, error) {
	r, err := s.get("latest.json")
	if err != nil {
		return nil, err
	}
	defer r.Close()
	return bounded(r, maxManifest)
}
func folder(seq int64) string { return fmt.Sprintf("r-%09d", seq) }
func openPlainDir(r *os.Root, name string) (*os.Root, error) {
	fi, err := r.Lstat(name)
	if err != nil {
		return nil, err
	}
	if !fi.IsDir() || reparse(fi) {
		return nil, errors.New("папка обновлений является ссылкой или не каталогом")
	}
	return r.OpenRoot(name)
}
func openPlainFile(r *os.Root, name string) (*os.File, error) {
	fi, err := r.Lstat(name)
	if err != nil {
		return nil, err
	}
	if !fi.Mode().IsRegular() || reparse(fi) {
		return nil, errors.New("обнаружена ссылка вместо файла")
	}
	f, err := r.Open(name)
	if err != nil {
		return nil, err
	}
	after, err := f.Stat()
	if err != nil || !os.SameFile(fi, after) || reparse(after) {
		f.Close()
		return nil, errors.New("файл изменился во время проверки")
	}
	return f, nil
}
func dirEntries(r *os.Root) ([]fs.DirEntry, error) {
	f, err := r.Open(".")
	if err != nil {
		return nil, err
	}
	defer f.Close()
	return f.ReadDir(-1)
}
func verifyFile(r *os.Root, f asset) error {
	h, err := openPlainFile(r, f.Name)
	if err != nil {
		return err
	}
	defer h.Close()
	fi, err := h.Stat()
	if err != nil {
		return err
	}
	if fi.Size() != f.Bytes {
		return errors.New("размер установленного файла не совпадает")
	}
	sum := sha256.New()
	n, err := io.Copy(sum, io.LimitReader(h, f.Bytes+1))
	if err != nil {
		return err
	}
	if n != f.Bytes || hex.EncodeToString(sum.Sum(nil)) != f.SHA {
		return errors.New("контрольная сумма файла не совпадает")
	}
	return nil
}
func inspect(r *os.Root, pk ed25519.PublicKey, seq int64) (release, error) {
	var zero release
	f, err := openPlainFile(r, signedFile)
	if err != nil {
		return zero, err
	}
	data, err := bounded(f, maxManifest)
	f.Close()
	if err != nil {
		return zero, err
	}
	m, err := decodeRelease(data, pk, time.Time{}, false)
	if err != nil {
		return zero, err
	}
	if m.Sequence != seq {
		return zero, errors.New("номер версии не соответствует каталогу")
	}
	allow := map[string]bool{signedFile: true}
	for _, a := range m.Files {
		if err = verifyFile(r, a); err != nil {
			return zero, err
		}
		allow[a.Name] = true
	}
	entries, err := dirEntries(r)
	if err != nil {
		return zero, err
	}
	for _, e := range entries {
		if !allow[e.Name()] { // The optional diagnostic script may create inert logs.
			log := strings.HasSuffix(e.Name(), ".log")
			fi, e2 := r.Lstat(e.Name())
			if !log || e2 != nil || !fi.Mode().IsRegular() || reparse(fi) {
				return zero, errors.New("в каталоге версии есть неподписанные дополнительные файлы")
			}
		}
	}
	return m, nil
}
func sequences(r *os.Root) ([]int64, error) {
	e, err := dirEntries(r)
	if err != nil {
		return nil, err
	}
	var a []int64
	for _, it := range e {
		var n int64
		name := it.Name()
		if !strings.HasPrefix(name, "r-") {
			continue
		}
		if _, err = fmt.Sscanf(name, "r-%d", &n); err != nil || n <= 0 || n > 999999999 || name != folder(n) {
			continue
		}
		a = append(a, n)
	}
	sort.Slice(a, func(i, j int) bool { return a[i] > a[j] })
	return a, nil
}
func syncWrite(r *os.Root, name string, data []byte) error {
	f, err := r.OpenFile(name, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	if err != nil {
		return err
	}
	_, err = f.Write(data)
	if err == nil {
		err = f.Sync()
	}
	ce := f.Close()
	if err == nil {
		err = ce
	}
	return err
}
func install(versions *os.Root, raw []byte, pk ed25519.PublicKey, baseSeq int64, src source, now time.Time) (release, bool, error) {
	m, err := decodeRelease(raw, pk, now, true)
	if err != nil {
		return m, false, err
	}
	a, err := sequences(versions)
	if err != nil {
		return m, false, err
	}
	hi := baseSeq
	if len(a) > 0 && a[0] > hi {
		hi = a[0]
	}
	if m.Sequence < hi {
		return m, false, errors.New("предложена более старая версия")
	}
	if m.Sequence == hi {
		if m.Sequence == baseSeq {
			return m, false, nil
		}
		root, e := openPlainDir(versions, folder(hi))
		if e != nil {
			return m, false, e
		}
		defer root.Close()
		got, e := inspect(root, pk, hi)
		if e != nil {
			return m, false, e
		}
		if got.Version != m.Version || !sameFiles(got.Files, m.Files) {
			return m, false, errors.New("издатель изменил файлы уже опубликованного номера")
		}
		return m, false, nil
	}
	// No ZIP parser: signed fixed names + streaming content-addressed blobs.
	// mktemp-style exclusive directory on the SAME volume; never write into an old release.
	nonce := make([]byte, 16)
	if _, err = rand.Read(nonce); err != nil {
		return m, false, err
	}
	stage := ".stage-" + hex.EncodeToString(nonce)
	if err = versions.Mkdir(stage, 0700); err != nil {
		return m, false, err
	}
	defer versions.RemoveAll(stage)
	work, err := openPlainDir(versions, stage)
	if err != nil {
		return m, false, err
	}
	defer work.Close()
	for _, f := range m.Files {
		if err = pull(work, f, src); err != nil {
			return m, false, err
		}
	}
	if err = syncWrite(work, signedFile, raw); err != nil {
		return m, false, err
	}
	if _, err = inspect(work, pk, m.Sequence); err != nil {
		return m, false, err
	}
	if err = work.Close(); err != nil {
		return m, false, err
	} // Windows cannot rename an open directory handle.
	if _, e := versions.Lstat(folder(m.Sequence)); !errors.Is(e, fs.ErrNotExist) {
		return m, false, errors.New("целевая версия уже существует")
	}
	if err = versions.Rename(stage, folder(m.Sequence)); err != nil {
		return m, false, err
	}
	return m, true, nil
}
func sameFiles(a, b []asset) bool {
	if len(a) != len(b) {
		return false
	}
	x := map[string]asset{}
	for _, f := range a {
		x[f.Name] = f
	}
	for _, f := range b {
		if x[f.Name] != f {
			return false
		}
	}
	return true
}
func pull(r *os.Root, a asset, s source) error {
	rd, err := s.get("objects/sha256/" + a.SHA)
	if err != nil {
		return err
	}
	defer rd.Close()
	f, err := r.OpenFile(a.Name, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0700)
	if err != nil {
		return err
	}
	h := sha256.New()
	n, err := io.Copy(io.MultiWriter(f, h), io.LimitReader(rd, a.Bytes+1))
	if err == nil && (n != a.Bytes || hex.EncodeToString(h.Sum(nil)) != a.SHA) {
		err = errors.New("получены неверные байты, от обновления отказано")
	}
	if err == nil {
		err = f.Sync()
	}
	ce := f.Close()
	if err == nil {
		err = ce
	}
	return err
}
func config() (ed25519.PublicKey, int64, source, error) {
	pk, e := base64.StdEncoding.DecodeString(publisherKey)
	seq, se := strconv.ParseInt(bundledSequence, 10, 64)
	if e != nil || len(pk) != ed25519.PublicKeySize || se != nil || seq <= 0 || seq >= 999999999 {
		return nil, 0, source{}, errors.New("онлайн-обновления ещё не настроены издателем; базовая версия доступна")
	}
	s, e := newSource(feedURL, &http.Client{})
	return pk, seq, s, e
}

const bundledVersion = "v0.2.0-preview.13"

// Pins for the two original files included with THIS offline bundle. Never trust a
// neighboring checksum text file, and never treat the base as a signed new release.
var bundledAssets = []asset{
	{Name: gameEXE, Bytes: 97520128, SHA: "b493c1d53fb915f7805f360cfe42d1c3126e720dfc234a4b0f2feb99200f9a4b"},
	{Name: gamePCK, Bytes: 83761808, SHA: "cec1d303240119ec8a44c8d006198c24482aad2609dbf813140bef402b483a12"},
}

func verifyBundled(root *os.Root) error {
	for _, a := range bundledAssets {
		if err := verifyFile(root, a); err != nil {
			return fmt.Errorf("%s: %w", a.Name, err)
		}
	}
	return nil
}

// The engine owns its unique log after this checked exclusive reservation.
// Store logs in the installation root, never in the player's save directory.
func newLogPath(base string, root *os.Root) (string, error) {
	if err := root.Mkdir("logs", 0700); err != nil && !errors.Is(err, fs.ErrExist) {
		return "", err
	}
	dir, err := openPlainDir(root, "logs")
	if err != nil {
		return "", err
	}
	defer dir.Close()
	var id [8]byte
	if _, err := rand.Read(id[:]); err != nil {
		return "", err
	}
	name := "run-" + time.Now().Format("20060102-150405") + "-" + hex.EncodeToString(id[:]) + ".log"
	f, err := dir.OpenFile(name, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	if err != nil {
		return "", err
	}
	if err := f.Close(); err != nil {
		return "", err
	}
	return filepath.Join(base, "logs", name), nil
}

func launch(folder string, root *os.Root, args ...string) error {
	// The initial pair is trusted as part of the original offline distribution.
	for _, n := range []string{gameEXE, gamePCK} {
		f, e := openPlainFile(root, n)
		if e != nil {
			return e
		}
		f.Close()
	}
	c := exec.Command(filepath.Join(folder, gameEXE), args...)
	c.Dir = folder
	if e := c.Start(); e != nil {
		return e
	}
	return c.Process.Release()
}
func run(base, action string) error {
	if !filepath.IsAbs(base) {
		return errors.New("неизвестный каталог установки")
	}
	root, err := os.OpenRoot(base)
	if err != nil {
		return err
	}
	defer root.Close()
	pk, baseSeq, src, configuration := config()
	verifyOnly := action == "verify" || action == "self-test"
	logged := action == "log"
	if logged || verifyOnly {
		action = "play"
	}
	selected := func(dir string, checked *os.Root, version string) error {
		if verifyOnly {
			fmt.Println("OK", version)
			return nil
		}
		if logged {
			logName, err := newLogPath(base, root)
			if err != nil {
				return fmt.Errorf("не удалось создать журнал: %w", err)
			}
			if err := launch(dir, checked, "--log-file", logName); err != nil {
				return err
			}
			fmt.Println("LOG", logName)
			return nil
		}
		return launch(dir, checked)
	}
	baseRelease := func() error {
		if err := verifyBundled(root); err != nil {
			return fmt.Errorf("пара игры %s не прошла проверку: %w", bundledVersion, err)
		}
		return selected(base, root, bundledVersion)
	}
	if action == "base" {
		return baseRelease()
	}
	if action != "play" && action != "previous" && action != "update" {
		return errors.New("неизвестная команда")
	}
	if configuration != nil {
		if action == "play" || action == "previous" {
			return baseRelease()
		}
		return configuration
	}
	if action == "update" {
		if err = root.Mkdir("versions", 0700); err != nil && !errors.Is(err, fs.ErrExist) {
			return err
		}
	}
	versions, err := openPlainDir(root, "versions")
	if err != nil {
		if action != "update" && errors.Is(err, fs.ErrNotExist) {
			return baseRelease()
		}
		return err
	}
	defer versions.Close()
	if action == "update" {
		raw, e := src.latest()
		if e != nil {
			return e
		}
		m, changed, e := install(versions, raw, pk, baseSeq, src, time.Now())
		if e != nil {
			return e
		}
		if !changed && m.Sequence == baseSeq {
			// A signed catalogue equal to the bootstrap number must also describe
			// the pair actually next to this launcher. Never claim "latest" on a mix.
			for _, a := range m.Files {
				if e = verifyFile(root, a); e != nil {
					return fmt.Errorf("базовая сборка не совпадает с опубликованной: %w", e)
				}
			}
		}
		if changed {
			fmt.Printf("Установлена %s. Откройте лаунчер для запуска.\n", m.Version)
		} else {
			fmt.Printf("%s уже установлена.\n", m.Version)
		}
		return nil
	}
	numbers, e := sequences(versions)
	if e != nil {
		return e
	}
	var newer []int64
	for _, n := range numbers {
		if n > baseSeq {
			newer = append(newer, n)
		}
	}
	if action == "previous" && len(newer) > 0 {
		newer = newer[1:]
	}
	if len(newer) == 0 {
		return baseRelease()
	}
	sub := folder(newer[0])
	rd, e := openPlainDir(versions, sub)
	if e != nil {
		return e
	}
	defer rd.Close()
	m, e := inspect(rd, pk, newer[0])
	if e != nil {
		return fmt.Errorf("версия не прошла проверку: %w; используйте предыдущую или базовую", e)
	}
	fmt.Println("Запуск", m.Version)
	return selected(filepath.Join(base, "versions", sub), rd, m.Version)
}
func main() {
	if len(os.Args) == 2 && os.Args[1] == "--version" {
		fmt.Println(bundledVersion)
		return
	}
	if len(os.Args) != 2 || !strings.HasPrefix(os.Args[1], "--") {
		fmt.Fprintln(os.Stderr, "Вспомогательный модуль. Откройте DrinkTheOceanLauncher.exe. Для проверки: --verify.")
		os.Exit(2)
	}
	exe, err := os.Executable()
	if err == nil {
		err = run(filepath.Dir(exe), strings.TrimPrefix(os.Args[1], "--"))
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
