import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  afterRenderEffect,
  inject,
  viewChild,
} from '@angular/core';
import { ReactiveFormsModule } from '@angular/forms';
import { Banner } from '../../shared/banner/banner';
import { FieldError } from '../../shared/field-error/field-error';
import { UI_TEXTS } from '../../shared/ui-texts';
import { LoginFacade, PASSWORD_MAX_LENGTH, USERNAME_MAX_LENGTH } from './login.facade';

@Component({
  selector: 'app-login-page',
  imports: [ReactiveFormsModule, Banner, FieldError],
  providers: [LoginFacade],
  templateUrl: './login.page.html',
  styleUrl: './login.page.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class LoginPage {
  protected readonly facade = inject(LoginFacade);
  protected readonly texts = UI_TEXTS;
  protected readonly userNameMaxLength = USERNAME_MAX_LENGTH;
  protected readonly passwordMaxLength = PASSWORD_MAX_LENGTH;

  private readonly userName = viewChild.required<ElementRef<HTMLInputElement>>('userName');
  private readonly password = viewChild.required<ElementRef<HTMLInputElement>>('password');

  constructor() {
    afterRenderEffect(() => {
      const field = this.facade.focusRequest()?.field ?? 'userName';
      (field === 'userName' ? this.userName() : this.password()).nativeElement.focus();
    });
  }

  protected goToPassword(event: Event): void {
    event.preventDefault();
    this.password().nativeElement.focus();
  }
}
