import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import getCaseDetails from '@salesforce/apex/PartnerPortalCaseController.getCaseDetails';
import uploadFilesToCase from '@salesforce/apex/PartnerPortalCaseController.uploadFilesToCase';
import getCaseFeeds from '@salesforce/apex/PartnerPortalCaseController.getCaseFeeds';
import postCaseFeed from '@salesforce/apex/PartnerPortalCaseController.postCaseFeed';
import updatePortalCase from '@salesforce/apex/PartnerPortalCaseController.updatePortalCase';

export default class CaseDetailEndUser extends NavigationMixin(LightningElement) {
    @api recordId;
    @track caseId = '';
    @track caseData = {};
    @track feeds = [];
    @track filteredFeeds = [];
    @track isLoading = true;
    @track isSavingPost = false;
    @track isEndUser = true;
    @track isEditMode = false;
    @track isSaving = false;
    @track selectedFiles = [];
    
    // End user tabs
    @track endUserActiveTab = 'details';
    @track euNewComment = '';

    // Edit mode fields
    @track editCategory = '';
    @track editPriority = '';
    @track editDescription = '';

    wiredCaseResult;

    @wire(CurrentPageReference)
    getStateParameters(pageRef) {
        if (pageRef && pageRef.state) {
            const urlId = pageRef.state.c__caseId || pageRef.state.recordId || pageRef.state.id;
            if (urlId && urlId !== this.caseId) {
                this.caseId = urlId;
                this.loadFeeds();
            }
        }
    }

    categoryOptions = [
        { label: 'Technical Issue', value: 'Technical Issue' },
        { label: 'License Related', value: 'License Related' },
        { label: 'Billing', value: 'Billing' },
        { label: 'Feature Request', value: 'Feature Request' },
        { label: 'General Inquiry', value: 'General' }
    ];

    priorityOptions = [
        { label: 'Low', value: 'Low' },
        { label: 'Medium', value: 'Medium' },
        { label: 'High', value: 'High' }
    ];

    connectedCallback() {
        this.extractCaseId();
        this.loadFeeds();
    }

    extractCaseId() {
        const url = new URL(window.location.href);
        const urlId = url.searchParams.get('c__caseId') || url.searchParams.get('recordId') || url.searchParams.get('id');
        this.caseId = urlId || this.recordId || 'MOCK_CASE_DETAIL';
    }

    @wire(getCaseDetails, { caseId: '$caseId' })
    wiredCase(result) {
        this.wiredCaseResult = result;
        const { error, data } = result;
        if (data) {
            this.caseData = data;
            this.isLoading = false;
        } else if (error) {
            console.error('Error loading case details:', error);
            this.caseData = null;
            this.isLoading = false;
        } else {
            this.caseData = null;
            this.isLoading = false;
        }
    }

    loadFeeds() {
        this.isLoading = true;
        getCaseFeeds({ caseId: this.caseId })
            .then(data => {
                const sortedData = [...data].sort((a, b) => new Date(b.sortDate || b.createdDate) - new Date(a.sortDate || a.createdDate));
                this.feeds = sortedData.map((item, index) => {
                    const isEmail = item.type === 'Email';
                    
                    // Recipient parsing
                    let friendlyRecipients = '';
                    if (item.toAddress) {
                        friendlyRecipients = item.toAddress.split(',')
                            .map(email => {
                                const trimmed = email.trim();
                                const atIndex = trimmed.indexOf('@');
                                return atIndex !== -1 ? trimmed.substring(0, atIndex) : trimmed;
                            })
                            .join(', ');
                    }

                    // Snippet generation
                    const fullText = item.description || item.text || '';
                    let snippet = fullText.replace(/\s+/g, ' ');
                    if (snippet.length > 120) {
                        snippet = snippet.substring(0, 120) + '...';
                    }

                    // Email thread folding
                    let primaryBody = fullText;
                    let secondaryBody = '';
                    let hasThread = false;
                    const threadHeaders = [
                        /On\s+[A-Za-z]{3},\s+[A-Za-z]{3}\s+\d+,\s+\d{4}/i,
                        /-----Original Message-----/i,
                        /________________________________/
                    ];
                    let splitIndex = -1;
                    for (const regex of threadHeaders) {
                        const match = fullText.match(regex);
                        if (match) {
                            splitIndex = match.index;
                            break;
                        }
                    }
                    if (splitIndex !== -1) {
                        primaryBody = fullText.substring(0, splitIndex).trim();
                        secondaryBody = fullText.substring(splitIndex).trim();
                        hasThread = true;
                    }

                    const isExpanded = index < 3;

                    return {
                        ...item,
                        isEmail,
                        friendlyRecipients,
                        snippet,
                        primaryBody,
                        secondaryBody,
                        hasThread,
                        isThreadExpanded: false,
                        isExpanded,
                        commentInput: '',
                        createdDate: this.formatFeedDate(item.sortDate),
                        sortDate: item.sortDate,
                        comments: (item.comments || []).map(c => ({ ...c, createdDate: this.formatFeedDate(c.createdDate) })),
                        authorInitial: item.author ? item.author.charAt(0).toUpperCase() : 'U'
                    };
                });
                this.applyFeedFilter();
                this.isLoading = false;
            })
            .catch(error => {
                console.error('Error loading feeds:', error);
                this.isLoading = false;
            });
    }

    applyFeedFilter() {
        let baseFeeds = [...this.feeds];
        baseFeeds = baseFeeds.filter(f => f.text && f.text.trim() !== '');
        this.filteredFeeds = baseFeeds;
    }

    handleBack() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Case_Management__c'
            }
        });
    }

    // End User Tab Navigation
    handleEndUserTabClick(event) {
        this.endUserActiveTab = event.target.dataset.tab;
    }

    get isEndUserDetailsTab() { return this.endUserActiveTab === 'details'; }
    get isEndUserCommentsTab() { return this.endUserActiveTab === 'comments'; }
    get isEndUserHistoryTab() { return this.endUserActiveTab === 'history'; }

    get endUserDetailsTabClass() { return this.endUserActiveTab === 'details' ? 'eu-tab-pill eu-tab-active' : 'eu-tab-pill'; }
    get endUserCommentsTabClass() { return this.endUserActiveTab === 'comments' ? 'eu-tab-pill eu-tab-active' : 'eu-tab-pill'; }
    get endUserHistoryTabClass() { return this.endUserActiveTab === 'history' ? 'eu-tab-pill eu-tab-active' : 'eu-tab-pill'; }

    // End User Detail Computed Properties
    get displayCaseNumber() {
        let displayNum = this.caseData?.caseNumber;
        if (displayNum) {
            const matches = displayNum.match(/\d+$/);
            if (matches) {
                const numStr = parseInt(matches[0], 10).toString();
                return 'TKT-' + (numStr.length < 3 ? numStr.padStart(3, '0') : numStr);
            }
        }
        return displayNum || '';
    }

    get endUserCategory() {
        if (!this.caseData) return '-';
        const t = this.caseData.type;
        if (t === 'Problem') return 'Technical Issue';
        if (t === 'Feature Request') return 'Feature Request';
        if (t === 'Question') return 'License Related';
        if (t === 'Billing') return 'Billing';
        if (t === 'General' || t === 'General Inquiry') return 'General Inquiry';
        return t || '-';
    }

    get endUserCreatedDate() {
        return this.caseData?.createdDate || '-';
    }

    get endUserLastUpdated() {
        return this.getRelativeTime(this.caseData?.lastModifiedDate);
    }

    get endUserStatus() {
        return this.caseData?.status || '-';
    }

    get endUserStatusClass() {
        const s = (this.caseData?.status || '').toLowerCase().replace(/\s+/g, '-');
        return `eu-status-badge eu-status-${s}`;
    }

    get casePriority() {
        if (!this.caseData || !this.caseData.priority) {
            return '';
        }
        const p = this.caseData.priority;
        if (p === 'Low' || p === 'Medium' || p === 'High' || p === 'Critical') {
            return p;
        }
        const num = parseInt(p, 10);
        if (!isNaN(num)) {
            if (num >= 1 && num <= 3) return 'Low';
            if (num >= 4 && num <= 6) return 'Medium';
            if (num >= 7 && num <= 10) return 'High';
        }
        return p;
    }

    getRelativeTime(dateString) {
        if (!dateString) return 'Updated recently';
        try {
            const date = new Date(dateString);
            const now = new Date();
            const diffMs = now - date;
            const diffMins = Math.floor(diffMs / 60000);
            if (diffMins < 1) return 'Just now';
            if (diffMins < 60) return `${diffMins} minutes ago`;
            const diffHours = Math.floor(diffMins / 60);
            if (diffHours < 24) return `${diffHours} hour${diffHours > 1 ? 's' : ''} ago`;
            const diffDays = Math.floor(diffHours / 24);
            return `${diffDays} day${diffDays > 1 ? 's' : ''} ago`;
        } catch (e) {
            return 'Updated recently';
        }
    }

    get hasAttachments() {
        return this.caseData && this.caseData.attachments && this.caseData.attachments.length > 0;
    }

    get attachmentsCount() {
        return this.caseData && this.caseData.attachments ? this.caseData.attachments.length : 0;
    }

    // Comment posting
    handleEuCommentChange(event) {
        this.euNewComment = event.target.value;
    }

    handleEuPostComment() {
        if (!this.euNewComment.trim()) return;
        this.isSavingPost = true;
        postCaseFeed({ caseId: this.caseId, text: this.euNewComment })
            .then(newFeedItem => {
                const item = {
                    ...newFeedItem,
                    commentInput: '',
                    createdDate: this.formatFeedDate(newFeedItem.sortDate),
                    sortDate: new Date().toISOString(),
                    description: newFeedItem.text || '',
                    comments: [],
                    authorInitial: newFeedItem.author ? newFeedItem.author.charAt(0).toUpperCase() : 'U',
                    type: 'Post'
                };
                this.feeds = [item, ...this.feeds];
                this.euNewComment = '';
                this.applyFeedFilter();
                this.isSavingPost = false;
            })
            .catch(error => {
                console.error('Error posting comment:', error);
                this.isSavingPost = false;
            });
    }

    // History list
    get historyItems() {
        const items = [];
        if (this.caseData?.dateOpened) {
            items.push({
                id: 'history-created',
                action: 'Ticket Created',
                detail: `Case ${this.caseData.caseNumber || ''} was created`,
                date: this.endUserCreatedDate,
                dotClass: 'eu-dot-black'
            });
        }
        if (this.caseData?.lastModifiedBy) {
            const isClosed = this.caseData.status === 'Closed' || this.caseData.status === 'Resolved';
            items.push({
                id: 'history-modified',
                action: `Status changed to ${this.endUserStatus}`,
                detail: `Modified by ${this.caseData.lastModifiedBy}`,
                date: this.endUserLastUpdated,
                dotClass: isClosed ? 'eu-dot-green' : 'eu-dot-orange'
            });
        }
        if (this.caseData?.dateClosed && this.caseData.dateClosed !== '-') {
            items.push({
                id: 'history-closed',
                action: 'Case Closed',
                detail: `Case was closed on ${this.caseData.dateClosed}`,
                date: this.caseData.dateClosed,
                dotClass: 'eu-dot-green'
            });
        }
        return items;
    }

    formatFeedDate(dateString) {
        if (!dateString) return '';
        try {
            const d = new Date(dateString);
            const now = new Date();
            const diffMs = now - d;
            if (diffMs > 0) {
                const diffMins = Math.floor(diffMs / 60000);
                if (diffMins < 60) {
                    return `${diffMins || 1}m ago`;
                }
                const diffHours = Math.floor(diffMins / 60);
                if (diffHours < 24) {
                    return `${diffHours}h ago`;
                }
            }
            const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
            return `${months[d.getMonth()]} ${d.getDate()}, ${d.getFullYear()} at ${d.getHours() % 12 || 12}:${d.getMinutes().toString().padStart(2, '0')} ${d.getHours() >= 12 ? 'PM' : 'AM'}`;
        } catch (e) {
            return dateString;
        }
    }

    // Edit logic
    handleEditTicket() {
        this.editCategory = this.endUserCategory;
        this.editPriority = this.casePriority;
        this.editDescription = this.caseData?.description || '';
        this.isEditMode = true;
    }

    handleCancelEdit() {
        this.isEditMode = false;
    }

    handleEditCategoryChange(event) {
        this.editCategory = event.target.value;
    }

    handleEditPriorityChange(event) {
        this.editPriority = event.target.value;
    }

    handleEditDescriptionChange(event) {
        this.editDescription = event.target.value;
    }

    handleSaveChanges() {
        if (!this.editCategory || !this.editPriority) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'Please fill in all required fields.',
                variant: 'error'
            }));
            return;
        }

        this.isSaving = true;
        updatePortalCase({
            caseId: this.caseId,
            category: this.editCategory,
            priority: this.editPriority,
            description: this.editDescription
        })
            .then(() => {
                if (this.selectedFiles && this.selectedFiles.length > 0) {
                    return uploadFilesToCase({ caseId: this.caseId, files: this.selectedFiles });
                }
                return Promise.resolve();
            })
            .then(() => {
                this.selectedFiles = [];
                this.isEditMode = false;
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Ticket updated successfully.',
                    variant: 'success'
                }));
                return refreshApex(this.wiredCaseResult);
            })
            .catch(error => {
                console.error('Error updating case:', error);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: error.body ? error.body.message : error.message,
                    variant: 'error'
                }));
            })
            .finally(() => {
                this.isSaving = false;
            });
    }

    // File Uploader
    triggerFileSelect(event) {
        if (event.target.tagName === 'INPUT') {
            return;
        }
        const dropzone = event.currentTarget;
        const fileInput = dropzone.querySelector('input[type="file"]');
        if (fileInput) {
            fileInput.click();
        }
    }

    handleDragOver(event) {
        event.preventDefault();
        event.stopPropagation();
        event.dataTransfer.dropEffect = 'copy';
        event.currentTarget.classList.add('drag-over');
    }

    handleDragEnter(event) {
        event.preventDefault();
        event.stopPropagation();
        event.currentTarget.classList.add('drag-over');
    }

    handleDragLeave(event) {
        event.preventDefault();
        event.stopPropagation();
        event.currentTarget.classList.remove('drag-over');
    }

    handleDrop(event) {
        event.preventDefault();
        event.stopPropagation();
        event.currentTarget.classList.remove('drag-over');
        const files = event.dataTransfer.files;
        if (files && files.length > 0) {
            this.processFiles(files);
        }
    }

    handleFileChange(event) {
        const files = event.target.files;
        if (files && files.length > 0) {
            this.processFiles(files);
        }
    }

    processFiles(files) {
        for (let i = 0; i < files.length; i++) {
            const file = files[i];
            if (file.size > 10 * 1024 * 1024) {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'File Too Large',
                    message: `${file.name} exceeds the 10MB limit.`,
                    variant: 'error'
                }));
                continue;
            }
            if (this.selectedFiles.some(f => f.name === file.name)) {
                continue;
            }
            const friendlySize = this.formatBytes(file.size);
            this.readFileAsBase64(file)
                .then(base64Data => {
                    this.selectedFiles.push({
                        name: file.name,
                        friendlySize: friendlySize,
                        base64Data: base64Data
                    });
                    this.selectedFiles = [...this.selectedFiles];
                })
                .catch(error => {
                    console.error('Error reading file:', error);
                });
        }
    }

    readFileAsBase64(file) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => {
                const base64 = reader.result.split(',')[1];
                resolve(base64);
            };
            reader.onerror = error => reject(error);
            reader.readAsDataURL(file);
        });
    }

    formatBytes(bytes) {
        if (bytes === 0) return '0 Bytes';
        const k = 1024;
        const sizes = ['Bytes', 'KB', 'MB'];
        const i = Math.floor(Math.log(bytes) / Math.log(k));
        return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
    }

    handleRemoveFile(event) {
        event.stopPropagation();
        const fileName = event.target.dataset.name;
        this.selectedFiles = this.selectedFiles.filter(f => f.name !== fileName);
    }
}