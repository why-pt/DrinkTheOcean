// Offline publisher helper. Never accepts private keys and never publishes.
package main

import (
	"crypto/ed25519"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"time"
)

type Asset struct {
	Name  string `json:"name"`
	Bytes int64  `json:"bytes"`
	SHA   string `json:"sha256"`
}
type Manifest struct {
	Format   int     `json:"format"`
	Product  string  `json:"product"`
	Sequence int64   `json:"sequence"`
	Version  string  `json:"version"`
	Expires  string  `json:"expires_utc"`
	Files    []Asset `json:"files"`
}
type Envelope struct {
	Payload   []byte `json:"payload"`
	Signature []byte `json:"signature"`
}

func fresh(path string, data []byte) error {
	f, e := os.OpenFile(path, os.O_EXCL|os.O_CREATE|os.O_WRONLY, 0600)
	if e != nil {
		return e
	}
	_, e = f.Write(data)
	ce := f.Close()
	if e == nil {
		e = ce
	}
	return e
}
func prepare(v, n, x, build, out string) error {
	seq, e := strconv.ParseInt(n, 10, 64)
	if e != nil || seq < 1 || seq > 999999999 || !regexp.MustCompile(`^v[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}(-[a-z][a-z0-9]{0,15}\.[0-9]{1,7})?$`).MatchString(v) {
		return errors.New("bad sequence/version")
	}
	expiry, e := time.Parse(time.RFC3339, x)
	if e != nil || !expiry.After(time.Now()) {
		return errors.New("future RFC3339 expiry required")
	}
	if e = os.Mkdir(out, 0700); e != nil {
		return e
	}
	blobs := filepath.Join(out, "objects", "sha256")
	if e = os.MkdirAll(blobs, 0700); e != nil {
		return e
	}
	m := Manifest{Format: 1, Product: "NageEES/EVREI2.0:efim:windows-x86_64:preview", Sequence: seq, Version: v, Expires: x}
	for _, a := range []struct {
		name     string
		limit    int64
		optional bool
	}{{"DrinkTheOcean.exe", 384 << 20, false}, {"DrinkTheOcean.pck", 1536 << 20, false}, {"Start_With_Log.cmd", 64 << 10, true}} {
		p := filepath.Join(build, a.name)
		st, e := os.Lstat(p)
		if a.optional && os.IsNotExist(e) {
			continue
		}
		if e != nil {
			return e
		}
		if !st.Mode().IsRegular() || st.Size() < 1 || st.Size() > a.limit {
			return fmt.Errorf("invalid artifact %s", a.name)
		}
		f, e := os.Open(p)
		if e != nil {
			return e
		}
		tmp, e := os.CreateTemp(blobs, ".object-*")
		if e != nil {
			f.Close()
			return e
		}
		h := sha256.New()
		z, e := io.Copy(io.MultiWriter(tmp, h), io.LimitReader(f, a.limit+1))
		f.Close()
		ce := tmp.Close()
		if e != nil {
			return e
		}
		if ce != nil {
			return ce
		}
		if z != st.Size() {
			return errors.New("artifact changed during preparation")
		}
		digest := hex.EncodeToString(h.Sum(nil))
		target := filepath.Join(blobs, digest)
		if _, e = os.Lstat(target); os.IsNotExist(e) {
			if e = os.Rename(tmp.Name(), target); e != nil {
				return e
			}
		} else if e == nil {
			os.Remove(tmp.Name())
		} else {
			return e
		}
		m.Files = append(m.Files, Asset{a.name, z, digest})
	}
	b, e := json.Marshal(m)
	if e != nil {
		return e
	}
	return fresh(filepath.Join(out, "payload.json"), b)
}
func loadKey(path string) (ed25519.PublicKey, error) {
	b, e := os.ReadFile(path)
	if e != nil {
		return nil, e
	}
	p, _ := pem.Decode(b)
	if p == nil || p.Type != "PUBLIC KEY" {
		return nil, errors.New("expected PUBLIC KEY PEM (not a private key)")
	}
	key, e := x509.ParsePKIXPublicKey(p.Bytes)
	if e != nil {
		return nil, e
	}
	pk, ok := key.(ed25519.PublicKey)
	if !ok {
		return nil, errors.New("expected Ed25519 public key")
	}
	return pk, nil
}
func main() {
	a := os.Args[1:]
	var e error
	switch {
	case len(a) == 6 && a[0] == "prepare":
		e = prepare(a[1], a[2], a[3], a[4], a[5])
	case len(a) == 2 && a[0] == "key-id":
		var pk ed25519.PublicKey
		pk, e = loadKey(a[1])
		if e == nil {
			fmt.Println(base64.StdEncoding.EncodeToString(pk))
		}
	case len(a) == 5 && a[0] == "seal":
		var pk ed25519.PublicKey
		pk, e = loadKey(a[1])
		if e == nil {
			var p, s, b []byte
			p, e = os.ReadFile(a[2])
			if e == nil {
				s, e = os.ReadFile(a[3])
			}
			if e == nil && !ed25519.Verify(pk, p, s) {
				e = errors.New("signature does not match the selected public key and payload")
			}
			if e == nil {
				b, e = json.Marshal(Envelope{p, s})
			}
			if e == nil {
				e = fresh(a[4], b)
			}
		}
	default:
		e = errors.New("prepare <version> <sequence> <expires-utc> <input-pair-dir> <new-out-dir> | key-id <public.pem> | seal <public.pem> <payload.json> <signature.bin> <new-latest.json>")
	}
	if e != nil {
		fmt.Fprintln(os.Stderr, e)
		os.Exit(1)
	}
}
