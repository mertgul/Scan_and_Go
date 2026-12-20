import React, { useMemo, useRef, useState } from 'react';
import {
  AlertCircle,
  CheckCircle2,
  Download,
  FileSpreadsheet,
  Upload,
  X,
} from 'lucide-react';
import { csvToObjects, downloadCsv, parseBoolean, parseNumber } from '../../utils/csv';

/**
 * Ürün ve kuponlar için ortak CSV içe aktarma modalı.
 *
 * Akış: dosya seç → başlıkları doğrula → satırları doğrula → önizle →
 * yalnızca geçerli satırları içe aktar. Hatalı satırlar satır numarasıyla
 * birlikte raporlanır.
 */
export default function CsvImportModal({
  title,
  description,
  columns,
  onClose,
  onConfirm,
  isProcessing = false,
  uniqueKey,
  normalizeRow,
}) {
  const fileInputRef = useRef(null);
  const [fileName, setFileName] = useState('');
  const [records, setRecords] = useState([]);
  const [fileError, setFileError] = useState('');

  const validRecords = useMemo(
    () => records.filter((record) => record.__errors.length === 0),
    [records]
  );

  const downloadTemplate = () => {
    const escape = (value) => `"${String(value ?? '').replace(/"/g, '""')}"`;
    const headerRow = columns.map((column) => escape(column.key)).join(',');
    const exampleRow = columns
      .map((column) => escape(column.example ?? ''))
      .join(',');

    downloadCsv(
      `${title.toLowerCase().replace(/[^a-z0-9]+/gi, '-')}-sablon.csv`,
      [headerRow, exampleRow].join('\r\n')
    );
  };

  const validateRecords = (rawRecords) => {
    const seen = new Set();
    return rawRecords.map((raw, index) => {
      const errors = [];
      const normalized = { ...raw };

      columns.forEach((column) => {
        const value = raw[column.key];
        if (column.required && (value === undefined || String(value).trim() === '')) {
          errors.push(`"${column.label || column.key}" alanı zorunludur.`);
          return;
        }

        if (value === undefined || String(value).trim() === '') {
          normalized[column.key] = column.type === 'boolean' ? false : '';
          return;
        }

        if (column.type === 'number') {
          const parsed = parseNumber(value);
          if (parsed === null) {
            errors.push(`"${column.label || column.key}" sayısal olmalıdır (${value}).`);
          } else if (column.min !== undefined && parsed < column.min) {
            errors.push(`"${column.label || column.key}" en az ${column.min} olmalıdır.`);
          } else if (column.max !== undefined && parsed > column.max) {
            errors.push(`"${column.label || column.key}" en fazla ${column.max} olmalıdır.`);
          } else {
            normalized[column.key] = parsed;
          }
        } else if (column.type === 'boolean') {
          normalized[column.key] = parseBoolean(value);
        } else {
          normalized[column.key] = String(value).trim();
        }
      });

      if (uniqueKey && normalized[uniqueKey]) {
        const key = String(normalized[uniqueKey]).toLowerCase();
        if (seen.has(key)) {
          errors.push(`Tekrarlanan "${uniqueKey}" değeri: ${normalized[uniqueKey]}`);
        } else {
          seen.add(key);
        }
      }

      const extraErrors =
        typeof normalizeRow === 'function' ? normalizeRow(normalized) || [] : [];

      return {
        ...normalized,
        __errors: [...errors, ...extraErrors],
        __rowNumber: index + 2,
      };
    });
  };

  const handleFile = (file) => {
    if (!file) return;
    setFileError('');
    setFileName(file.name);

    if (!/\.csv$/i.test(file.name)) {
      setFileError('Lütfen .csv uzantılı bir dosya seçin.');
      setRecords([]);
      return;
    }

    const reader = new FileReader();
    reader.onload = () => {
      try {
        const { headers, records: rawRecords } = csvToObjects(String(reader.result || ''));
        if (rawRecords.length === 0) {
          setFileError('Dosya boş veya yalnızca başlık satırı içeriyor.');
          setRecords([]);
          return;
        }

        const missingColumns = columns
          .filter((column) => column.required)
          .filter((column) => !headers.includes(column.key))
          .map((column) => column.key);

        if (missingColumns.length > 0) {
          setFileError(
            `Eksik zorunlu sütun(lar): ${missingColumns.join(', ')}. Şablonu indirip yeniden deneyin.`
          );
          setRecords([]);
          return;
        }

        setRecords(validateRecords(rawRecords));
      } catch (err) {
        setFileError(`CSV okunamadı: ${err.message}`);
        setRecords([]);
      }
    };
    reader.readAsText(file, 'UTF-8');
  };

  const errorRows = records.filter((record) => record.__errors.length > 0);

  const handleConfirm = () => {
    if (validRecords.length === 0) return;
    onConfirm(
      validRecords.map(({ __errors, __rowNumber, ...record }) => record)
    );
  };

  return (
    <div className="modal-overlay">
      <div className="modal-content" style={{ maxWidth: '760px' }}>
        <div className="modal-header">
          <div>
            <h3 className="modal-title">{title}</h3>
            <p className="card-subtitle">{description}</p>
          </div>
          <button
            type="button"
            className="modal-close-btn"
            onClick={onClose}
            data-modal-close
            aria-label="Kapat"
          >
            <X size={20} />
          </button>
        </div>

        <div className="modal-body">
          <div className="csv-import-toolbar">
            <input
              ref={fileInputRef}
              type="file"
              accept=".csv,text/csv"
              hidden
              onChange={(event) => handleFile(event.target.files?.[0])}
            />
            <button
              type="button"
              className="csv-dropzone"
              onClick={() => fileInputRef.current?.click()}
            >
              <FileSpreadsheet size={26} />
              <span style={{ fontWeight: 600 }}>
                {fileName || 'CSV dosyası seçmek için tıklayın'}
              </span>
              <span style={{ fontSize: '11.5px', color: 'var(--text-muted)' }}>
                UTF-8, virgül veya noktalı virgül ayırıcı desteklenir
              </span>
            </button>
            <button type="button" className="btn btn-secondary" onClick={downloadTemplate}>
              <Download size={15} /> Şablon İndir
            </button>
          </div>

          {fileError && (
            <div className="alert alert-danger">
              <AlertCircle size={16} />
              <span>{fileError}</span>
            </div>
          )}

          {records.length > 0 && (
            <>
              <div className="csv-import-summary">
                <div className="csv-summary-tile success">
                  <span>Geçerli satır</span>
                  <strong>{validRecords.length}</strong>
                </div>
                <div className={`csv-summary-tile ${errorRows.length > 0 ? 'danger' : ''}`}>
                  <span>Hatalı satır</span>
                  <strong>{errorRows.length}</strong>
                </div>
                <div className="csv-summary-tile">
                  <span>Toplam satır</span>
                  <strong>{records.length}</strong>
                </div>
              </div>

              {errorRows.length > 0 && (
                <div className="csv-error-list">
                  <div className="csv-error-title">
                    <AlertCircle size={15} />
                    Düzeltilmesi gereken satırlar (yalnızca geçerli satırlar içe aktarılacak)
                  </div>
                  <ul>
                    {errorRows.slice(0, 12).map((record) => (
                      <li key={record.__rowNumber}>
                        <strong>Satır {record.__rowNumber}:</strong>{' '}
                        {record.__errors.join(' ')}
                      </li>
                    ))}
                    {errorRows.length > 12 && (
                      <li>... ve {errorRows.length - 12} hatalı satır daha.</li>
                    )}
                  </ul>
                </div>
              )}

              <div>
                <div className="csv-preview-title">
                  <CheckCircle2 size={15} /> Önizleme (ilk {Math.min(validRecords.length, 6)} satır)
                </div>
                <div className="table-container csv-preview-table">
                  <table className="data-table">
                    <thead>
                      <tr>
                        {columns.map((column) => (
                          <th key={column.key}>{column.label || column.key}</th>
                        ))}
                      </tr>
                    </thead>
                    <tbody>
                      {validRecords.slice(0, 6).map((record) => (
                        <tr key={record.__rowNumber}>
                          {columns.map((column) => (
                            <td key={column.key}>
                              {String(record[column.key] ?? '')}
                            </td>
                          ))}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>
            </>
          )}
        </div>

        <div className="modal-footer">
          <button type="button" className="btn btn-secondary" onClick={onClose} disabled={isProcessing}>
            İptal
          </button>
          <button
            type="button"
            className="btn btn-primary"
            onClick={handleConfirm}
            disabled={validRecords.length === 0 || isProcessing}
          >
            <Upload size={15} />
            {isProcessing
              ? 'İçe aktarılıyor...'
              : `${validRecords.length} satırı içe aktar`}
          </button>
        </div>
      </div>
    </div>
  );
}
