import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { AuthService } from '../../core/auth/auth.service';
import { SessionStore } from '../../core/auth/session.store';
import { Icon } from '../../shared/icon/icon';
import { UI_TEXTS } from '../../shared/ui-texts';
import { ViewSwitch } from './view-switch';

@Component({
  selector: 'app-app-bar',
  imports: [Icon, ViewSwitch],
  templateUrl: './app-bar.html',
  styleUrl: './app-bar.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class AppBar {
  protected readonly auth = inject(AuthService);
  protected readonly userName = inject(SessionStore).userName;
  protected readonly texts = UI_TEXTS;
}
