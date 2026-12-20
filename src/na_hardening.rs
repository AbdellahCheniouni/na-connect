//! Safer starting values for NA Connect. They are only defaults: the person can still change
//! each one in Settings, and a signed custom.txt (if any) wins over them.
use hbb_common::config::DEFAULT_SETTINGS;

const SAFE_DEFAULTS: &[(&str, &str)] = &[
    ("enable-terminal", "N"),
    ("enable-tunnel", "N"),
    ("enable-block-input", "N"),
    ("enable-lan-discovery", "N"),
    // A session lasts until the person at this computer closes it (no idle time limit).
    ("allow-auto-disconnect", "N"),
    ("temporary-password-length", "8"),
];

pub fn apply_defaults() {
    let mut defaults = DEFAULT_SETTINGS.write().unwrap();
    for (key, value) in SAFE_DEFAULTS {
        defaults
            .entry((*key).to_owned())
            .or_insert_with(|| (*value).to_owned());
    }
}

/// A server address and key hidden in the file name of an exe ("...-host=evil.example,key=...")
/// is the usual way to send people to a rogue server, so NA Connect never reads them from there.
pub fn exe_name_license_allowed() -> bool {
    false
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn defaults_are_applied_and_do_not_override_existing() {
        DEFAULT_SETTINGS
            .write()
            .unwrap()
            .insert("enable-terminal".to_owned(), "Y".to_owned());
        apply_defaults();
        let mut defaults = DEFAULT_SETTINGS.write().unwrap();
        assert_eq!(defaults.get("enable-terminal").map(String::as_str), Some("Y"));
        assert_eq!(defaults.get("enable-tunnel").map(String::as_str), Some("N"));
        assert_eq!(
            defaults.get("temporary-password-length").map(String::as_str),
            Some("8")
        );
        for (key, _) in SAFE_DEFAULTS {
            defaults.remove(*key);
        }
    }

    #[test]
    fn exe_name_cannot_choose_the_server() {
        assert!(!exe_name_license_allowed());
    }
}
