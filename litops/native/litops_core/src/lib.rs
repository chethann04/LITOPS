use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_int};

/// Pure-Rust zero-allocation VTU USN validator.
/// Pattern: 1 digit + 2 ASCII letters + 2 digits + 2-3 ASCII letters + 2-3 digits.
/// Example: 4MC22CS001, 4MC23IS045, 4MC22MCA01.
#[inline]
pub fn is_valid_usn_str(input: &str) -> bool {
    let bytes = input.trim().as_bytes();
    let len = bytes.len();
    if !(9..=11).contains(&len) {
        return false;
    }
    if !bytes[0].is_ascii_digit() {
        return false;
    }
    if !bytes[1].is_ascii_alphabetic() || !bytes[2].is_ascii_alphabetic() {
        return false;
    }
    if !bytes[3].is_ascii_digit() || !bytes[4].is_ascii_digit() {
        return false;
    }

    // Parse 2 or 3 branch letters
    let mut i = 5;
    let mut branch_len = 0;
    while i < len && bytes[i].is_ascii_alphabetic() {
        branch_len += 1;
        i += 1;
    }
    if !(2..=3).contains(&branch_len) {
        return false;
    }

    // Parse 2 or 3 trailing digits
    let mut roll_len = 0;
    while i < len && bytes[i].is_ascii_digit() {
        roll_len += 1;
        i += 1;
    }
    i == len && (2..=3).contains(&roll_len)
}

/// Extract a clean uppercase VTU USN from raw barcode/QR scanner output.
/// Handles ]C1 prefixes, null bytes, surrounding asterisks, URLs, and query strings.
pub fn extract_usn_str(raw: &str) -> String {
    let mut cleaned = raw.replace('\0', "").trim().to_string();
    if cleaned.len() >= 3 && cleaned[..3].eq_ignore_ascii_case("]C1") {
        cleaned = cleaned[3..].trim().to_string();
    }
    cleaned = cleaned.trim_matches('*').trim().to_string();

    // Direct match fast path
    let upper = cleaned.to_ascii_uppercase();
    if is_valid_usn_str(&upper) {
        return upper;
    }

    // Scan contiguous ASCII alphanumeric tokens for a valid USN
    for token in upper.split(|c: char| !c.is_ascii_alphanumeric()) {
        if is_valid_usn_str(token) {
            return token.to_string();
        }
    }

    upper
}

/// Fast zero-allocation fuzzy match score for instant student/event search.
/// Returns 0 for no match, higher positive score for better match.
pub fn fuzzy_score_str(query: &str, candidate: &str) -> i32 {
    let q = query.trim().to_ascii_lowercase();
    let c = candidate.trim().to_ascii_lowercase();
    if q.is_empty() {
        return 1;
    }
    if c.is_empty() {
        return 0;
    }
    if c == q {
        return 1000;
    }
    if c.starts_with(&q) {
        return 800 - (c.len() as i32 - q.len() as i32).min(200);
    }
    if let Some(pos) = c.find(&q) {
        return 500 - (pos as i32).min(200);
    }

    // Subsequence match
    let mut qi = q.bytes().peekable();
    let mut consecutive = 0i32;
    let mut score = 0i32;
    for cb in c.bytes() {
        if let Some(&qb) = qi.peek() {
            if cb == qb {
                consecutive += 1;
                score += 10 + consecutive * 5;
                qi.next();
            } else {
                consecutive = 0;
            }
        } else {
            break;
        }
    }
    if qi.peek().is_none() {
        score
    } else {
        0
    }
}

/// Helper to safely read a C string pointer as UTF-8 &str.
unsafe fn ptr_to_str<'a>(ptr: *const c_char) -> &'a str {
    if ptr.is_null() {
        return "";
    }
    CStr::from_ptr(ptr).to_str().unwrap_or("")
}

/// FFI: Check whether `usn_ptr` is a valid VTU USN. Returns 1 if valid, 0 otherwise.
#[no_mangle]
pub extern "C" fn litops_validate_usn(usn_ptr: *const c_char) -> c_int {
    let s = unsafe { ptr_to_str(usn_ptr) };
    if is_valid_usn_str(s) { 1 } else { 0 }
}

/// FFI: Extract clean uppercase USN from raw scan string.
/// Caller must free the returned pointer with `litops_free_string`.
#[no_mangle]
pub extern "C" fn litops_extract_usn(raw_ptr: *const c_char) -> *mut c_char {
    let s = unsafe { ptr_to_str(raw_ptr) };
    let out = extract_usn_str(s);
    CString::new(out)
        .unwrap_or_else(|_| CString::new("").unwrap())
        .into_raw()
}

/// FFI: Score fuzzy match between `query_ptr` and `candidate_ptr`.
#[no_mangle]
pub extern "C" fn litops_fuzzy_score(
    query_ptr: *const c_char,
    candidate_ptr: *const c_char,
) -> c_int {
    let q = unsafe { ptr_to_str(query_ptr) };
    let c = unsafe { ptr_to_str(candidate_ptr) };
    fuzzy_score_str(q, c)
}

/// FFI: Free a string allocated by `litops_extract_usn`.
#[no_mangle]
pub extern "C" fn litops_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            let _ = CString::from_raw(ptr);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_vtu_usns() {
        assert!(is_valid_usn_str("4MC22CS001"));
        assert!(is_valid_usn_str("4MC22MCA01"));
        assert!(is_valid_usn_str("1ms21cs123"));
        assert!(!is_valid_usn_str("AB"));
        assert!(!is_valid_usn_str("4MC22CS0001"));
        assert!(!is_valid_usn_str(""));
    }

    #[test]
    fn extracts_usn_from_scanner_inputs() {
        assert_eq!(extract_usn_str("]C14MC22IS100"), "4MC22IS100");
        assert_eq!(extract_usn_str("*4MC22CS001*\0"), "4MC22CS001");
        assert_eq!(
            extract_usn_str("https://example.com/verify?usn=4mc22cs001"),
            "4MC22CS001"
        );
        assert_eq!(
            extract_usn_str("Name: Vijay, USN: 4MC22CS001, Year: 4"),
            "4MC22CS001"
        );
    }

    #[test]
    fn scores_fuzzy_matches() {
        assert_eq!(fuzzy_score_str("chethan", "chethan"), 1000);
        assert!(fuzzy_score_str("che", "chethan") > fuzzy_score_str("tan", "chethan"));
        assert!(fuzzy_score_str("chth", "chethan") > 0);
        assert_eq!(fuzzy_score_str("xyz", "chethan"), 0);
    }
}
