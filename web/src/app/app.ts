import { Component, ChangeDetectionStrategy } from '@angular/core';
import { RouterOutlet } from '@angular/router';
import { UploadProgress } from './components/upload-progress/upload-progress';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, UploadProgress],
  templateUrl: './app.html',
  changeDetection: ChangeDetectionStrategy.Eager,
  styleUrl: './app.css',
})
export class App {}
