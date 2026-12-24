import { Routes } from '@angular/router';
import { Categories } from './routes/categories/categories';
import { Category } from './routes/category/category';
import { Duplicates } from './routes/duplicates/duplicates';
import { Provision } from './routes/provision/provision';
import { Stats } from './routes/stats/stats';
import { Trash } from './routes/trash/trash';

export const routes: Routes = [
  { path: '', component: Provision },
  { path: 'categories', component: Categories },
  { path: 'category/:id', component: Category },
  { path: 'uncategorised', component: Category },
  { path: 'favourites', component: Category },
  { path: 'continue-watching', component: Category },
  { path: 'search', component: Category },
  { path: 'trash', component: Trash },
  { path: 'duplicates', component: Duplicates },
  { path: 'stats', component: Stats },
  { path: '**', redirectTo: '' },
];
