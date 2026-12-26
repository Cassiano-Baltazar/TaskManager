import { DestroyRef, Injectable, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormControl, FormGroup, ValidatorFn, Validators } from '@angular/forms';
import { Router } from '@angular/router';
import { HttpStatus, toApiError } from '../../core/api/api-error';
import { AuthService } from '../../core/auth/auth.service';
import { SessionStore } from '../../core/auth/session.store';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS } from '../../shared/ui-texts';

export type LoginField = 'userName' | 'password';

export interface LoginBanner {
  readonly kind: 'warning' | 'error';
  readonly text: string;
}

export const USERNAME_MAX_LENGTH = 100;
export const PASSWORD_MAX_LENGTH = 128;

const FIELDS: readonly LoginField[] = ['userName', 'password'];
const REQUIRED_TEXT: Record<LoginField, string> = {
  userName: UI_TEXTS['validation.username'],
  password: UI_TEXTS['validation.password'],
};

const notBlank: ValidatorFn = (control) =>
  String(control.value).trim() ? null : { required: true };

/** Screen logic of the login. */
@Injectable()
export class LoginFacade {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);

  readonly form = new FormGroup({
    userName: new FormControl('', { nonNullable: true, validators: notBlank }),
    password: new FormControl('', { nonNullable: true, validators: Validators.required }),
  });
  private readonly submitted = signal(false);
  readonly loading = signal(false);
  readonly banner = signal<LoginBanner | null>(null);
  /** A new object on each request, so asking twice for the same field focuses it again. */
  readonly focusRequest = signal<{ field: LoginField } | null>(null);

  constructor() {
    inject(ToastService).dismiss();
    if (inject(SessionStore).expired()) {
      this.banner.set({ kind: 'warning', text: UI_TEXTS['login.sessionExpired'] });
    }
  }

  fieldError(field: LoginField): string | null {
    const { errors } = this.form.controls[field];
    if (errors?.['api']) return errors['api'] as string;
    return errors?.['required'] && this.submitted() ? REQUIRED_TEXT[field] : null;
  }

  submit(): void {
    if (this.loading()) return;
    this.submitted.set(true);
    if (this.form.invalid) {
      this.focusFirstInvalid();
      return;
    }
    const { userName, password } = this.form.getRawValue();
    this.setLoading(true);
    this.banner.set(null);
    this.auth
      .login(userName.trim(), password)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: () => this.openList(),
        error: (error: unknown) => this.fail(error),
      });
  }

  /** The list is loaded on demand, so opening it can fail like any request. */
  private openList(): void {
    this.router.navigateByUrl('/tasks').catch(() => {
      this.setLoading(false);
      this.showError(UI_TEXTS['error.network']);
    });
  }

  private setLoading(loading: boolean): void {
    this.loading.set(loading);
    if (loading) this.form.disable();
    else this.form.enable();
  }

  private fail(error: unknown): void {
    this.setLoading(false);
    const { status, message, fieldErrors } = toApiError(error, {
      [HttpStatus.unauthorized]: UI_TEXTS['login.invalid'],
    });
    if (status === HttpStatus.unauthorized) this.clearPassword();
    if (!this.showFieldErrors(fieldErrors)) this.showError(message);
  }

  private clearPassword(): void {
    this.submitted.set(false);
    this.form.controls.password.reset();
  }

  /** The disabled form lost the focus, so it goes back to the last field. */
  private showError(text: string): void {
    this.banner.set({ kind: 'error', text });
    this.focusRequest.set({ field: 'password' });
  }

  private showFieldErrors(fieldErrors: Readonly<Record<string, string>>): boolean {
    const rejected = FIELDS.filter((field) => fieldErrors[field]);
    for (const field of rejected) this.form.controls[field].setErrors({ api: fieldErrors[field] });
    if (rejected.length) this.focusFirstInvalid();
    return rejected.length > 0;
  }

  private focusFirstInvalid(): void {
    const field = FIELDS.find((name) => this.form.controls[name].invalid);
    if (field) this.focusRequest.set({ field });
  }
}
