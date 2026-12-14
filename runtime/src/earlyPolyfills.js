/* Early pure-JS Web-global polyfills evaluated at line 1 of t3runtime.js before any module imports run. */
(function installEarlyOhosPolyfills(g) {
  if (typeof g.queueMicrotask !== "function") {
    g.queueMicrotask = function queueMicrotask(cb) {
      Promise.resolve().then(cb);
    };
  }

  if (typeof g.DOMException !== "function") {
    class PolyfillDOMException extends Error {
      constructor(message, name) {
        super(message || "");
        this.name = name || "Error";
      }
    }
    g.DOMException = PolyfillDOMException;
  }

  if (typeof g.TextEncoder !== "function") {
    class PolyfillTextEncoder {
      constructor() {
        this.encoding = "utf-8";
      }
      encode(input) {
        const str = input === undefined || input === null ? "" : String(input);
        const bytes = [];
        for (let i = 0; i < str.length; i += 1) {
          let cp = str.charCodeAt(i);
          if (cp >= 0xd800 && cp <= 0xdbff && i + 1 < str.length) {
            const low = str.charCodeAt(i + 1);
            if (low >= 0xdc00 && low <= 0xdfff) {
              cp = ((cp - 0xd800) << 10) + (low - 0xdc00) + 0x10000;
              i += 1;
            }
          }
          if (cp < 0x80) {
            bytes.push(cp);
          } else if (cp < 0x800) {
            bytes.push(0xc0 | (cp >> 6), 0x80 | (cp & 0x3f));
          } else if (cp < 0x10000) {
            bytes.push(0xe0 | (cp >> 12), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f));
          } else {
            bytes.push(
              0xf0 | (cp >> 18),
              0x80 | ((cp >> 12) & 0x3f),
              0x80 | ((cp >> 6) & 0x3f),
              0x80 | (cp & 0x3f),
            );
          }
        }
        return Uint8Array.from(bytes);
      }
      encodeInto(source, destination) {
        const encoded = this.encode(source);
        const written = Math.min(encoded.length, destination.length);
        destination.set(encoded.subarray(0, written));
        return { read: source.length, written };
      }
    }
    g.TextEncoder = PolyfillTextEncoder;
  }

  if (typeof g.TextDecoder !== "function") {
    class PolyfillTextDecoder {
      constructor(label, options) {
        this.encoding = label ? String(label).toLowerCase() : "utf-8";
        this.fatal = Boolean(options && options.fatal);
        this.ignoreBOM = Boolean(options && options.ignoreBOM);
      }
      decode(input) {
        if (input === undefined || input === null) return "";
        const bytes =
          input instanceof ArrayBuffer
            ? new Uint8Array(input)
            : new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
        let i = 0;
        if (!this.ignoreBOM && bytes.length >= 3 && bytes[0] === 0xef && bytes[1] === 0xbb && bytes[2] === 0xbf) {
          i = 3;
        }
        let out = "";
        while (i < bytes.length) {
          const b0 = bytes[i];
          if (b0 < 0x80) {
            out += String.fromCharCode(b0);
            i += 1;
          } else if ((b0 & 0xe0) === 0xc0 && i + 1 < bytes.length) {
            const cp = ((b0 & 0x1f) << 6) | (bytes[i + 1] & 0x3f);
            out += String.fromCharCode(cp);
            i += 2;
          } else if ((b0 & 0xf0) === 0xe0 && i + 2 < bytes.length) {
            const cp = ((b0 & 0x0f) << 12) | ((bytes[i + 1] & 0x3f) << 6) | (bytes[i + 2] & 0x3f);
            out += String.fromCharCode(cp);
            i += 3;
          } else if ((b0 & 0xf8) === 0xf0 && i + 3 < bytes.length) {
            const cp =
              ((b0 & 0x07) << 18) |
              ((bytes[i + 1] & 0x3f) << 12) |
              ((bytes[i + 2] & 0x3f) << 6) |
              (bytes[i + 3] & 0x3f);
            out += String.fromCodePoint(cp);
            i += 4;
          } else {
            out += "\ufffd";
            i += 1;
          }
        }
        return out;
      }
    }
    g.TextDecoder = PolyfillTextDecoder;
  }

  if (typeof g.AbortSignal !== "function") {
    class PolyfillAbortSignal {
      constructor() {
        this.aborted = false;
        this.reason = undefined;
        this.onabort = null;
        this._listeners = [];
      }
      addEventListener(type, listener, options) {
        if (type !== "abort" || typeof listener !== "function") return;
        const once = Boolean(options && typeof options === "object" && options.once);
        this._listeners.push({ listener, once });
      }
      removeEventListener(type, listener) {
        if (type !== "abort") return;
        this._listeners = this._listeners.filter((e) => e.listener !== listener);
      }
      throwIfAborted() {
        if (this.aborted) {
          throw this.reason !== undefined ? this.reason : new g.DOMException("Aborted", "AbortError");
        }
      }
      _trigger(reason) {
        if (this.aborted) return;
        this.aborted = true;
        this.reason = reason !== undefined ? reason : new g.DOMException("Aborted", "AbortError");
        const event = { type: "abort", target: this };
        if (typeof this.onabort === "function") {
          try {
            this.onabort(event);
          } catch {}
        }
        const copy = this._listeners.slice();
        this._listeners = this._listeners.filter((e) => !e.once);
        for (let i = 0; i < copy.length; i += 1) {
          try {
            copy[i].listener(event);
          } catch {}
        }
      }
      static abort(reason) {
        const sig = new PolyfillAbortSignal();
        sig._trigger(reason);
        return sig;
      }
      static timeout(ms) {
        const sig = new PolyfillAbortSignal();
        setTimeout(() => sig._trigger(new g.DOMException("Timeout", "TimeoutError")), ms);
        return sig;
      }
      static any(signals) {
        const combined = new PolyfillAbortSignal();
        const list = Array.from(signals || []);
        for (let i = 0; i < list.length; i += 1) {
          const s = list[i];
          if (s && s.aborted) {
            combined._trigger(s.reason);
            return combined;
          }
          if (s && typeof s.addEventListener === "function") {
            s.addEventListener("abort", () => combined._trigger(s.reason), { once: true });
          }
        }
        return combined;
      }
    }
    g.AbortSignal = PolyfillAbortSignal;
  }

  if (typeof g.AbortController !== "function") {
    class PolyfillAbortController {
      constructor() {
        this.signal = new g.AbortSignal();
      }
      abort(reason) {
        if (typeof this.signal._trigger === "function") {
          this.signal._trigger(reason);
        }
      }
    }
    g.AbortController = PolyfillAbortController;
  }

  if (typeof g.Blob !== "function") {
    class PolyfillBlob {
      constructor(parts, options) {
        this._parts = parts || [];
        this.type = (options && options.type) || "";
        this.size = 0;
        for (let i = 0; i < this._parts.length; i += 1) {
          const p = this._parts[i];
          if (typeof p === "string") this.size += new g.TextEncoder().encode(p).byteLength;
          else if (p && typeof p.byteLength === "number") this.size += p.byteLength;
          else if (p && typeof p.size === "number") this.size += p.size;
        }
      }
      async arrayBuffer() {
        const chunks = [];
        let total = 0;
        for (let i = 0; i < this._parts.length; i += 1) {
          const p = this._parts[i];
          let arr;
          if (typeof p === "string") arr = new g.TextEncoder().encode(p);
          else if (p instanceof ArrayBuffer) arr = new Uint8Array(p);
          else if (p && p.buffer instanceof ArrayBuffer) arr = new Uint8Array(p.buffer, p.byteOffset || 0, p.byteLength);
          else if (p && typeof p.arrayBuffer === "function") arr = new Uint8Array(await p.arrayBuffer());
          else arr = new Uint8Array(0);
          chunks.push(arr);
          total += arr.byteLength;
        }
        const merged = new Uint8Array(total);
        let offset = 0;
        for (let i = 0; i < chunks.length; i += 1) {
          merged.set(chunks[i], offset);
          offset += chunks[i].byteLength;
        }
        return merged.buffer;
      }
      async text() {
        return new g.TextDecoder().decode(await this.arrayBuffer());
      }
    }
    g.Blob = PolyfillBlob;
  }

  if (typeof g.File !== "function") {
    class PolyfillFile extends g.Blob {
      constructor(parts, name, options) {
        super(parts, options);
        this.name = String(name || "");
        this.lastModified = (options && options.lastModified) || Date.now();
      }
    }
    g.File = PolyfillFile;
  }

  if (typeof g.crypto !== "object" || g.crypto === null || typeof g.crypto.getRandomValues !== "function") {
    const readRandom = (len) => {
      if (typeof g.__t3HostRandomBytes === "function") {
        return g.__t3HostRandomBytes(len);
      }
      const fallback = new Uint8Array(len);
      for (let i = 0; i < len; i += 1) {
        fallback[i] = Math.floor(Math.random() * 256);
      }
      return fallback;
    };
    const cryptoShim = {
      getRandomValues(array) {
        if (array === null || array === undefined) return array;
        const bytes = readRandom(array.byteLength);
        new Uint8Array(array.buffer, array.byteOffset, array.byteLength).set(bytes);
        return array;
      },
      randomUUID() {
        const bytes = readRandom(16);
        bytes[6] = (bytes[6] & 0x0f) | 0x40;
        bytes[8] = (bytes[8] & 0x3f) | 0x80;
        let hex = "";
        for (let i = 0; i < 16; i += 1) {
          hex += bytes[i].toString(16).padStart(2, "0");
        }
        return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
      },
    };
    g.crypto = cryptoShim;
  }

  const B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  if (typeof g.btoa !== "function") {
    g.btoa = function btoa(str) {
      const s = String(str);
      let out = "";
      for (let i = 0; i < s.length; i += 3) {
        const a = s.charCodeAt(i) & 0xff;
        const b = i + 1 < s.length ? s.charCodeAt(i + 1) & 0xff : -1;
        const c = i + 2 < s.length ? s.charCodeAt(i + 2) & 0xff : -1;
        out += B64[a >> 2];
        out += B64[((a & 3) << 4) | (b >= 0 ? b >> 4 : 0)];
        out += b >= 0 ? B64[((b & 15) << 2) | (c >= 0 ? c >> 6 : 0)] : "=";
        out += c >= 0 ? B64[c & 63] : "=";
      }
      return out;
    };
  }
  if (typeof g.atob !== "function") {
    g.atob = function atob(input) {
      const clean = String(input).replace(/[\s=]+/g, "");
      let out = "";
      let buf = 0;
      let bits = 0;
      for (let i = 0; i < clean.length; i += 1) {
        const val = B64.indexOf(clean[i]);
        if (val === -1) continue;
        buf = (buf << 6) | val;
        bits += 6;
        if (bits >= 8) {
          bits -= 8;
          out += String.fromCharCode((buf >> bits) & 0xff);
        }
      }
      return out;
    };
  }
})(typeof globalThis !== "undefined" ? globalThis : this);
