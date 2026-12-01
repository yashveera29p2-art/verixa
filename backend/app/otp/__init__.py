"""Phone-number login with our own SMS OTP (no Firebase SMS / billing)."""

from __future__ import annotations

import logging
import secrets

from ..config import settings
from . import codes, messagecentral
from .accounts import account_exists, custom_token_for
from .codes import OtpError
from .limits import OtpLimits
from .sms import send_otp
from . import truecaller

log = logging.getLogger("verixa.otp")

_secret = (settings.otp_secret or secrets.token_hex(32)).encode()
limits = OtpLimits(settings.sms_daily_cap)


def _test_codes() -> dict[str, str]:
    out = {}
    for pair in settings.test_phones.split(","):
        if ":" in pair:
            phone, code = pair.split(":", 1)
            out[codes.normalise_phone(phone)] = code.strip()
    return out


class RateLimited(OtpError):
    def __init__(self, message: str, retry_after: int):
        super().__init__(message)
        self.retry_after = retry_after


def start(raw_phone: str, client: str) -> tuple[str, str]:
    """Sends a code. Returns (normalised phone, session token)."""
    phone = codes.normalise_phone(raw_phone)
    test = _test_codes().get(phone)
    if test:
        return phone, codes.issue(_secret, phone, test)

    if not limits.resend.hit(phone):
        wait = limits.resend.retry_after(phone)
        raise RateLimited(f"Please wait {wait} seconds before asking for a new code.", wait)
    if not limits.per_phone.hit(phone) or not limits.per_ip.hit(client):
        raise RateLimited("Too many codes requested. Please try again in an hour.", 3600)
    if not limits.daily.take():
        log.error("daily SMS cap (%d) reached", settings.sms_daily_cap)
        raise RateLimited("We can’t send more codes today. Please try again tomorrow.", 3600)

    if settings.sms_provider.strip() == "messagecentral":
        # VerifyNow generates the code and checks it on their side.
        vid = messagecentral.send(phone)
        log.info("otp sent to %s****%s via VerifyNow", phone[:5], phone[-2:])
        return phone, codes.issue_remote(_secret, phone, vid)

    code = codes.new_code()
    send_otp(phone, code)
    log.info("otp sent to %s****%s", phone[:5], phone[-2:])
    return phone, codes.issue(_secret, phone, code)


def exists(raw_phone: str, client: str) -> tuple[str, bool]:
    """Returns (normalised phone, whether an account already owns it).
    Lets "Create account" send existing users to "Log in" instead."""
    phone = codes.normalise_phone(raw_phone)
    if not limits.lookups.hit(client):
        raise RateLimited("Too many requests. Please try again later.", 3600)
    return phone, account_exists(phone)


def finish(token: str, code: str) -> tuple[str, str, bool]:
    """Checks the code. Returns (phone, Firebase custom token, is_new_user)."""
    session, _ = codes.read(token)
    if not limits.attempts.hit(session.sid) or not limits.failed_phone.hit(session.phone):
        raise RateLimited("Too many wrong codes. Request a new code in a few minutes.", 600)
    if session.remote_id:
        session = codes.check_remote(_secret, token)
        messagecentral.validate(session.remote_id, "".join(c for c in code if c.isdigit()))
    else:
        session = codes.check(_secret, token, code)
    if not limits.used.claim(session.sid, session.expires):
        raise OtpError("This code was already used. Tap “Resend code” to get a new one.")
    firebase_token, is_new = custom_token_for(session.phone)
    return session.phone, firebase_token, is_new


def login_method(raw_phone: str) -> tuple[str, str]:
    """How the app should verify [raw_phone]: "code" for team test numbers
    (fixed code, no SMS) and, when VERIXA_LOGIN_MODE is "code", for
    everyone (SMS code); otherwise "truecaller"."""
    phone = codes.normalise_phone(raw_phone)
    if phone in _test_codes() or settings.login_mode.strip().lower() == "code":
        return phone, "code"
    return phone, "truecaller"


def finish_truecaller(client: str, *, authorization_code: str = "", code_verifier: str = "",
                      access_token: str = "") -> tuple[str, str, bool]:
    """Checks a Truecaller verification with Truecaller's server and signs in
    to the verified number's account. Returns (phone, Firebase token, is_new)."""
    if not limits.lookups.hit(client):
        raise RateLimited("Too many requests. Please try again later.", 3600)
    if authorization_code and code_verifier:
        phone = truecaller.phone_from_oauth(authorization_code, code_verifier)
    elif access_token:
        phone = truecaller.phone_from_access_token(access_token)
    else:
        raise OtpError("We couldn’t confirm your number with Truecaller. Please try again.")
    firebase_token, is_new = custom_token_for(phone)
    log.info("truecaller login %s****%s", phone[:5], phone[-2:])
    return phone, firebase_token, is_new
