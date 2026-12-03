import { expect, type Page } from '@playwright/test';
import { randomUUID } from 'node:crypto';

export function newSessionId(): string {
  return 'T5' + randomUUID().replaceAll('-', '').slice(0, 14);
}

export async function logIn(page: Page, id = newSessionId()): Promise<void> {
  await page.goto('/');
  const field = page.getByRole('textbox');
  // Форма появляется раньше, чем приложение подставляет стартовое значение.
  await expect(field).toHaveValue(/^[A-Za-z0-9]{4,20}$/);
  await field.fill(id);
  await page.getByRole('button', { name: 'Login', exact: true }).click();
  await expect(page.getByRole('button', { name: 'Logout', exact: true })).toBeVisible();
  await expect(page.locator('#place')).toHaveText(/\[-?\d+\]/);
}

export async function logOut(page: Page): Promise<void> {
  await page.getByRole('button', { name: 'Logout', exact: true }).click();
  await expect(page.getByRole('textbox')).toBeVisible();
}
