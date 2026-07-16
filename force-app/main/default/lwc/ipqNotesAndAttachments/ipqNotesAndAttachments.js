import { LightningElement, api, wire } from 'lwc';
import getIPQFiles from '@salesforce/apex/IPQDynamicFieldController.getIPQFiles';
import renameContentDocument from '@salesforce/apex/IPQDynamicFieldController.renameContentDocument';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import { NavigationMixin } from 'lightning/navigation';

const DEFAULT_PAGE_SIZE = 5;
const FILE_TYPE_MAP = {
    CSV: { iconName: 'doctype:csv', displayType: 'csv' },
    DOC: { iconName: 'doctype:word', displayType: 'doc' },
    DOCX: { iconName: 'doctype:word', displayType: 'docx' },
    EXCEL: { iconName: 'doctype:excel', displayType: 'xls' },
    EXCEL_X: { iconName: 'doctype:excel', displayType: 'xlsx' },
    GIF: { iconName: 'doctype:image', displayType: 'gif' },
    HTML: { iconName: 'doctype:html', displayType: 'html' },
    JPG: { iconName: 'doctype:image', displayType: 'jpg' },
    JPEG: { iconName: 'doctype:image', displayType: 'jpeg' },
    PDF: { iconName: 'doctype:pdf', displayType: 'pdf' },
    PNG: { iconName: 'doctype:image', displayType: 'png' },
    PPT: { iconName: 'doctype:ppt', displayType: 'ppt' },
    PPTX: { iconName: 'doctype:ppt', displayType: 'pptx' },
    TEXT: { iconName: 'doctype:txt', displayType: 'txt' },
    TXT: { iconName: 'doctype:txt', displayType: 'txt' },
    WORD: { iconName: 'doctype:word', displayType: 'doc' },
    WORD_X: { iconName: 'doctype:word', displayType: 'docx' },
    XLS: { iconName: 'doctype:excel', displayType: 'xls' },
    XLSX: { iconName: 'doctype:excel', displayType: 'xlsx' }
};

export default class IpqNotesAndAttachments extends NavigationMixin(LightningElement) {
    @api recordId;

    files = [];
    wiredResult;

    acceptedFormats = [
        '.pdf', '.png', '.jpg', '.jpeg', '.gif', '.doc', '.docx',
        '.xls', '.xlsx', '.ppt', '.pptx', '.txt', '.csv', '.html'
    ];

    @wire(getIPQFiles, { recordId: '$recordId' })
    wiredFiles(result) {
        this.wiredResult = result;

        if (result.data) {
            this.files = result.data.map((file) => {
                const fileTypeDetails = this.getFileTypeDetails(file.fileType);

                return {
                    id: file.id,
                    title: file.title,
                    iconName: fileTypeDetails.iconName,
                    displayType: fileTypeDetails.displayType,
                    formattedSize: this.formatFileSize(file.size),
                    formattedDate: this.formatDate(file.createdDate)
                };
            });
        } else if (result.error) {
            this.showToast('Error', result.error.body?.message || 'Failed to load files.', 'error');
        }
    }

    get hasFiles() {
        return this.files.length > 0;
    }

    get visibleFiles() {
        return this.files.slice(0, DEFAULT_PAGE_SIZE);
    }

    get cardTitle() {
        return `Notes & Attachments (${this.files.length})`;
    }

    handleUploadFinished(event) {
        const uploadedFiles = event.detail.files.map((file) => ({
            documentId: file.documentId,
            displayName: file.name.startsWith('IPQ_') ? file.name : `IPQ_${file.name}`
        }));

        Promise.all(
            uploadedFiles.map((file) =>
                renameContentDocument({
                    contentDocumentId: file.documentId,
                    newTitle: file.displayName
                })
            )
        )
            .then(() => refreshApex(this.wiredResult))
            .then(() => {
                this.showToast('Success', 'Files uploaded successfully.', 'success');
            })
            .catch((error) => {
                this.showToast('Error', error.body?.message || 'Failed to upload files.', 'error');
            });
    }

    handlePreview(event) {
        const fileId = event.currentTarget.dataset.id;

        this[NavigationMixin.Navigate]({
            type: 'standard__namedPage',
            attributes: {
                pageName: 'filePreview'
            },
            state: {
                selectedRecordId: fileId
            }
        });
    }

    getFileTypeDetails(fileType) {
        return FILE_TYPE_MAP[fileType] || {
            iconName: 'doctype:attachment',
            displayType: fileType ? fileType.toLowerCase() : 'file'
        };
    }

    formatDate(dateValue) {
        if (!dateValue) {
            return '';
        }

        const date = new Date(dateValue);
        const day = String(date.getDate()).padStart(2, '0');
        const month = date.toLocaleString('en-GB', { month: 'short' });
        const year = date.getFullYear();

        return `${day}-${month}-${year}`;
    }

    renderedCallback() {
        if (!this.isLoaded) {
            const style = document.createElement('style');
            style.textContent = `
   
        .card-actions .slds-form-element__label {
            display: none !important;
       }

        .card-actions .slds-file-selector__dropzone {
            border: none !important;
        }

        .card-actions .slds-medium-show {
            display: none !important;
        }

        .card-actions .slds-button__icon {
            display: none !important;
        }

        .card-actions .slds-file-selector_files .slds-file-selector__body{
            cursor: pointer !important;
        }
            `;

            document.head.appendChild(style);
            this.isLoaded = true;
        }
    }

    formatFileSize(bytes) {
        if (!bytes) {
            return '0 B';
        }

        if (bytes < 1024) {
            return `${bytes} B`;
        }

        const kilobytes = bytes / 1024;
        if (kilobytes < 1024) {
            return `${Math.round(kilobytes)} KB`;
        }

        const megabytes = kilobytes / 1024;
        return `${megabytes.toFixed(1)} MB`;
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }
}