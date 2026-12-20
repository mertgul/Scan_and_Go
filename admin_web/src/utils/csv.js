/**
 * Hafif CSV yardımcıları.
 *
 * Harici bir paket kullanmadan; tırnaklı alanlar, kaçış karakterleri,
 * CRLF/LF satır sonları ve `,` / `;` ayırıcılarını destekler.
 */

/** CSV metnini hücre dizilerine ayırır. */
export function parseCsv(text, delimiter) {
  const source = String(text ?? '').replace(/^\uFEFF/, '');
  if (!source.trim()) return [];

  const detected =
    delimiter ||
    (source.split('\n')[0].split(';').length > source.split('\n')[0].split(',').length
      ? ';'
      : ',');

  const rows = [];
  let row = [];
  let cell = '';
  let inQuotes = false;

  for (let i = 0; i < source.length; i += 1) {
    const char = source[i];
    const next = source[i + 1];

    if (inQuotes) {
      if (char === '"' && next === '"') {
        cell += '"';
        i += 1;
      } else if (char === '"') {
        inQuotes = false;
      } else {
        cell += char;
      }
      continue;
    }

    if (char === '"') {
      inQuotes = true;
    } else if (char === detected) {
      row.push(cell);
      cell = '';
    } else if (char === '\n') {
      row.push(cell);
      rows.push(row);
      row = [];
      cell = '';
    } else if (char === '\r') {
      // CRLF satır sonunun \r kısmını yok say.
    } else {
      cell += char;
    }
  }

  if (cell.length > 0 || row.length > 0) {
    row.push(cell);
    rows.push(row);
  }

  return rows.filter((r) => r.some((value) => String(value).trim() !== ''));
}

/** CSV metnini başlık anahtarlı nesnelere dönüştürür. */
export function csvToObjects(text) {
  const rows = parseCsv(text);
  if (rows.length === 0) return { headers: [], records: [] };

  const headers = rows[0].map((header) =>
    String(header).trim().replace(/^\uFEFF/, '')
  );
  const records = rows.slice(1).map((row) => {
    const record = {};
    headers.forEach((header, index) => {
      record[header] = row[index] !== undefined ? String(row[index]).trim() : '';
    });
    return record;
  });

  return { headers, records };
}

function escapeCell(value) {
  if (value === null || value === undefined) return '';
  let str = String(value);
  // CSV / Spreadsheet Formula Injection koruması (=, +, -, @, TAB, CR ile başlayan hücreleri etkisizleştir)
  if (/^[=+\-@\t\r]/.test(str)) {
    str = `'${str}`;
  }
  if (/[",;\r\n]/.test(str)) {
    return `"${str.replace(/"/g, '""')}"`;
  }
  return str;
}

/**
 * Nesne dizisini CSV metnine dönüştürür.
 * @param {Array<object>} rows
 * @param {Array<{key:string,label?:string}>} columns
 */
export function toCsv(rows, columns) {
  const header = columns.map((column) => escapeCell(column.label || column.key));
  const body = rows.map((row) =>
    columns.map((column) => escapeCell(row[column.key])).join(',')
  );
  return [header.join(','), ...body].join('\r\n');
}

/** Tarayıcıda CSV dosyası indirir. */
export function downloadCsv(filename, content) {
  const blob = new Blob([`\uFEFF${content}`], {
    type: 'text/csv;charset=utf-8;',
  });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename.endsWith('.csv') ? filename : `${filename}.csv`;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(url);
}

/** "true/1/evet" gibi değerleri boolean'a çevirir. */
export function parseBoolean(value, fallback = false) {
  if (value === null || value === undefined || value === '') return fallback;
  const normalized = String(value).trim().toLowerCase();
  return ['1', 'true', 'evet', 'yes', 'aktif', 'active'].includes(normalized);
}

/** Virgül/nokta ondalık ayırıcılarını tolere ederek sayı üretir. */
export function parseNumber(value) {
  if (value === null || value === undefined || String(value).trim() === '') {
    return null;
  }
  const normalized = String(value).trim().replace(/\s/g, '').replace(',', '.');
  const parsed = Number(normalized);
  return Number.isFinite(parsed) ? parsed : null;
}
