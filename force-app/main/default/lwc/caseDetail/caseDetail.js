import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import getCaseDetails from '@salesforce/apex/PartnerPortalCaseController.getCaseDetails';
import uploadFilesToCase from '@salesforce/apex/PartnerPortalCaseController.uploadFilesToCase';
import getCaseFeeds from '@salesforce/apex/PartnerPortalCaseController.getCaseFeeds';
import postCaseFeed from '@salesforce/apex/PartnerPortalCaseController.postCaseFeed';
import postCaseComment from '@salesforce/apex/PartnerPortalCaseController.postCaseComment';
import closePortalCase from '@salesforce/apex/PartnerPortalCaseController.closePortalCase';
import updatePortalCase from '@salesforce/apex/PartnerPortalCaseController.updatePortalCase';
import INV_LOGO_PARTNER from '@salesforce/resourceUrl/inv_logo_partner_prtal';

import getEndUserDashboardData from '@salesforce/apex/PartnerPortalDashboardController.getEndUserDashboardData';

export default class CaseDetail extends NavigationMixin(LightningElement) {
    @api recordId;
    @track caseId = '';
    @track caseData = {};
    @track feeds = [];
    @track filteredFeeds = [];
    @track activeTab = 'details';
    @track feedTab = 'interactions';
    @track feedSearchKey = '';
    @track newPostText = '';
    @track isLoading = true;
    @track isSavingPost = false;
    @track isSavingComment = false;
    @track isPrintMode = false;
    @track isCloseModalOpen = false;
    @track isEndUser = false;
    @track isEditMode = false;
    @track isSaving = false;
    @track selectedFiles = [];

    // End user tabs
    @track endUserActiveTab = 'details';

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
                if (!this.isPrintMode) {
                    this.loadFeeds();
                }
            }
        }
    }

    // Category and Priority options for edit form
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

    @wire(getEndUserDashboardData)
    wiredEndUserData({ error, data }) {
        if (data) {
            this.isEndUser = data.isEndUser;
        } else if (error) {
            console.error('Error loading end user info:', error);
        }
    }

    connectedCallback() {
        this.extractCaseId();
        const url = new URL(window.location.href);
        this.isPrintMode = url.searchParams.get('c__print') === 'true' || url.searchParams.get('print') === 'true';
        if (this.isPrintMode) {
            this.injectPrintStyles();
        } else {
            this.loadFeeds();
        }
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

                    // First 3 items are expanded by default, the rest are collapsed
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

    handleRefresh() {
        this.loadFeeds();
    }

    // ──── End User Tab Navigation ────
    handleEndUserTabClick(event) {
        this.endUserActiveTab = event.target.dataset.tab;
    }

    get isEndUserDetailsTab() { return this.endUserActiveTab === 'details'; }
    get isEndUserCommentsTab() { return this.endUserActiveTab === 'comments'; }
    get isEndUserHistoryTab() { return this.endUserActiveTab === 'history'; }

    get endUserDetailsTabClass() { return this.endUserActiveTab === 'details' ? 'eu-tab-pill eu-tab-active' : 'eu-tab-pill'; }
    get endUserCommentsTabClass() { return this.endUserActiveTab === 'comments' ? 'eu-tab-pill eu-tab-active' : 'eu-tab-pill'; }
    get endUserHistoryTabClass() { return this.endUserActiveTab === 'history' ? 'eu-tab-pill eu-tab-active' : 'eu-tab-pill'; }

    // ──── End User Detail Computed Properties ────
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

    // ──── Edit Mode Handlers ────
    handleEditTicket() {
        // Initialize edit fields from current case data
        this.editCategory = this.endUserCategory;
        this.editPriority = this.casePriority;
        this.editDescription = this.caseData?.description_c || this.caseData?.description || '';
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

    // ──── End User Comment Posting (in Comments tab) ────
    @track euNewComment = '';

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
                    type: 'Post',
                    typeClass: 'interaction-type-badge type-post'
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

    // ──── History Data (computed from feeds + case data) ────
    get historyItems() {
        const items = [];

        // Case creation
        if (this.caseData?.dateOpened) {
            items.push({
                id: 'history-created',
                action: this.isEndUser ? 'Ticket Created' : 'Case Created',
                detail: `Case ${this.caseData.caseNumber || ''} was created`,
                date: this.isEndUser ? this.endUserCreatedDate : this.caseData.dateOpened,
                dotClass: 'eu-dot-black',
                icon: 'utility:new'
            });
        }

        // Last modified
        if (this.caseData?.lastModifiedBy) {
            const isClosed = this.caseData.status === 'Closed' || this.caseData.status === 'Resolved';
            items.push({
                id: 'history-modified',
                action: this.isEndUser 
                    ? `Status changed to ${this.endUserStatus}` 
                    : 'Last Modified',
                detail: `Modified by ${this.caseData.lastModifiedBy}`,
                date: this.isEndUser ? this.endUserLastUpdated : '',
                dotClass: isClosed ? 'eu-dot-green' : 'eu-dot-orange',
                icon: 'utility:edit'
            });
        }

        // If case is closed
        if (this.caseData?.dateClosed && this.caseData.dateClosed !== '-') {
            items.push({
                id: 'history-closed',
                action: 'Case Closed',
                detail: `Case was closed on ${this.caseData.dateClosed}`,
                date: this.caseData.dateClosed,
                dotClass: 'eu-dot-green',
                icon: 'utility:check'
            });
        }

        return items;
    }

    // ──── Partner View Tabs navigation ────
    handleTabClick(event) {
        this.activeTab = event.target.dataset.tab;
    }

    get partnerLogoUrl() { return INV_LOGO_PARTNER; }
    get isDetailsActive() { return this.activeTab === 'details'; }
    get isRelatedActive() { return this.activeTab === 'related'; }

    get detailsTabClass() { return this.activeTab === 'details' ? 'tab-pill active' : 'tab-pill'; }
    get relatedTabClass() { return this.activeTab === 'related' ? 'tab-pill active' : 'tab-pill'; }

    // Left Feed Tab navigation
    handleFeedTabClick(event) {
        const tab = event.target.dataset.tab;
        if (tab === 'feedback' && this.isFeedbackDisabled) {
            return;
        }
        this.feedTab = tab;
        this.applyFeedFilter();
    }

    get isFeedbackDisabled() {
        if (!this.caseData || !this.caseData.status) {
            return true;
        }
        const status = this.caseData.status.toLowerCase();
        return status !== 'closed' && status !== 'resolved';
    }

    get isAllUpdatesTabActive() { return this.feedTab === 'all'; }
    get isEmailsTabActive() { return this.feedTab === 'emails'; }
    get isInteractionsTabActive() { return this.feedTab === 'interactions'; }
    get isFeedbackTabActive() { return this.feedTab === 'feedback'; }

    get allUpdatesTabClass() { return this.feedTab === 'all' ? 'feed-tab-pill active' : 'feed-tab-pill'; }
    get emailsTabClass() { return this.feedTab === 'emails' ? 'feed-tab-pill active' : 'feed-tab-pill'; }
    get interactionsTabClass() { return this.feedTab === 'interactions' ? 'feed-tab-pill active' : 'feed-tab-pill'; }
    get feedbackTabClass() { return this.feedTab === 'feedback' ? 'feed-tab-pill active' : 'feed-tab-pill'; }

    get formattedCaseData() {
        if (!this.caseData) return null;
        const format = (val) => (!val || val === '-' || val === 'null' ? '—' : val);
        return {
            ...this.caseData,
            caseNumber: format(this.caseData.caseNumber),
            status: format(this.caseData.status),
            customerAccount: format(this.caseData.customerAccount),
            priority: format(this.casePriority),
            accountName: format(this.caseData.accountName),
            type: format(this.caseData.type),
            reason: format(this.caseData.reason),
            origin: format(this.caseData.origin),
            contactName: format(this.caseData.contactName),
            contactPhone: format(this.caseData.contactPhone),
            contactEmail: format(this.caseData.contactEmail),
            dateOpened: format(this.caseData.dateOpened),
            dateClosed: format(this.caseData.dateClosed),
            product: format(this.caseData.product),
            subject: format(this.caseData.subject),
            description: format(this.caseData.description_c || this.caseData.description),
            lastModifiedBy: this.caseData.lastModifiedBy ? this.caseData.lastModifiedBy : '—'
        };
    }

    handleToggleExpand(event) {
        const feedId = event.currentTarget.dataset.id;
        this.feeds = this.feeds.map(f => {
            if (f.id === feedId) {
                return { ...f, isExpanded: !f.isExpanded };
            }
            return f;
        });
        this.applyFeedFilter();
    }

    handleExpandEmail(event) {
        event.stopPropagation();
        const feedId = event.currentTarget.dataset.id;
        this.feeds = this.feeds.map(f => {
            if (f.id === feedId) {
                return { ...f, isThreadExpanded: true };
            }
            return f;
        });
        this.applyFeedFilter();
    }

    get showCloseButton() {
        return this.caseData && this.caseData.status && this.caseData.status !== 'Closed';
    }

    get hasAsset() {
        return !!(this.caseData && this.caseData.assetId);
    }

    get assetCount() {
        return this.hasAsset ? 1 : 0;
    }

    get hasAttachments() {
        return this.caseData && this.caseData.attachments && this.caseData.attachments.length > 0;
    }

    get attachmentsCount() {
        return this.caseData && this.caseData.attachments ? this.caseData.attachments.length : 0;
    }

    @track closeReason = '';
    @track closeComment = '';

    get reasonOptions() {
        return [
            { label: 'Resolved', value: 'Resolved' },
            { label: 'No longer an issue', value: 'No longer an issue' },
            { label: 'Duplicate', value: 'Duplicate' },
            { label: 'Other', value: 'Other' }
        ];
    }

    handleCloseReasonChange(event) {
        this.closeReason = event.detail.value || event.target.value;
    }

    handleCloseCommentChange(event) {
        this.closeComment = event.target.value;
    }

    handleCloseCase() {
        this.closeReason = '';
        this.closeComment = '';
        this.isCloseModalOpen = true;
    }

    handleCloseCloseModal() {
        this.isCloseModalOpen = false;
    }

    handleConfirmCloseCase() {
        console.log('test');
        if (!this.closeReason) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'Please select a reason for closing the case.',
                variant: 'error'
            }));
            return;
        }

        this.isCloseModalOpen = false;
        this.isLoading = true;
        closePortalCase({ caseId: this.caseId, reason: this.closeReason, comment: this.closeComment })
            .then(() => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Case closed successfully',
                    variant: 'success'
                }));
                //this.feedTab = 'feedback';
                 this.handleBack();
                return refreshApex(this.wiredCaseResult);
            })
            .catch(error => {
                console.error('Error closing case:', error);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: error.body ? error.body.message : error.message,
                    variant: 'error'
                }));
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    get casePriority() {
        if (!this.caseData || !this.caseData.priority) {
            return '';
        }
        const p = this.caseData.priority;

        // If the Apex layer already returned a humanized label, pass it through
        if (p === 'Low' || p === 'Medium' || p === 'High' || p === 'Critical') {
            return p;
        }

        // Range-based mapping for numeric Salesforce priority values
        // 1–3  → Low
        // 4–6  → Medium
        // 7–10 → High
        const num = parseInt(p, 10);
        if (!isNaN(num)) {
            if (num >= 1 && num <= 3) return 'Low';
            if (num >= 4 && num <= 6) return 'Medium';
            if (num >= 7 && num <= 10) return 'High';
        }

        // Fallback: return raw value if unrecognised
        return p;
    }

    handleBack() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Case_Management__c'
            }
        });
    }

    // Search feed
    handleFeedSearch(event) {
        this.feedSearchKey = event.target.value.toLowerCase();
        this.applyFeedFilter();
    }

    applyFeedFilter() {
        let baseFeeds = [...this.feeds];
        
        // Filter out empty feeds
        baseFeeds = baseFeeds.filter(f => f.text && f.text.trim() !== '');
        
        // Filter by tab
        if (this.feedTab === 'emails') {
            baseFeeds = baseFeeds.filter(f => f.type === 'Email');
        } else if (this.feedTab === 'interactions') {
            baseFeeds = baseFeeds.filter(f => f.type === 'Email' || f.type === 'Post' || f.type === 'Comment');
        } else if (this.feedTab === 'feedback') {
            baseFeeds = [];
        }
        
        // Filter by search key
        if (this.feedSearchKey) {
            baseFeeds = baseFeeds.filter(f =>
                (f.text && f.text.toLowerCase().includes(this.feedSearchKey)) ||
                (f.description && f.description.toLowerCase().includes(this.feedSearchKey)) ||
                (f.author && f.author.toLowerCase().includes(this.feedSearchKey)) ||
                (f.type && f.type.toLowerCase().includes(this.feedSearchKey))
            );
        }
        
        this.filteredFeeds = baseFeeds;
    }

    // Post update
    handlePostTextChange(event) {
        this.newPostText = event.target.value;
    }

    handleShare() {
        if (!this.newPostText.trim()) {
            return;
        }
        this.isSavingPost = true;
        postCaseFeed({ caseId: this.caseId, text: this.newPostText })
            .then(newFeedItem => {
                const item = {
                    ...newFeedItem,
                    commentInput: '',
                    createdDate: this.formatFeedDate(newFeedItem.sortDate),
                    sortDate: new Date().toISOString(),
                    description: newFeedItem.text || '',
                    comments: [],
                    authorInitial: newFeedItem.author ? newFeedItem.author.charAt(0).toUpperCase() : 'U',
                    type: 'Post',
                    typeClass: 'interaction-type-badge type-post'
                };
                this.feeds.unshift(item);
                this.newPostText = '';
                const textarea = this.template.querySelector('.post-textarea');
                if (textarea) {
                    textarea.value = '';
                }
                this.applyFeedFilter();
                this.isSavingPost = false;
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Feed post created successfully',
                    variant: 'success'
                }));
            })
            .catch(error => {
                console.error('Error posting feed:', error);
                this.isSavingPost = false;
            });
    }

    // Comment inputs
    handleCommentInputChange(event) {
        const feedId = event.target.dataset.id;
        const value = event.target.value;
        this.feeds = this.feeds.map(f => {
            if (f.id === feedId) {
                return { ...f, commentInput: value };
            }
            return f;
        });
    }

    handleCommentSubmit(event) {
        const feedId = event.target.dataset.id;
        const feedItem = this.feeds.find(f => f.id === feedId);
        if (!feedItem || !feedItem.commentInput.trim()) {
            return;
        }

        this.isSavingComment = true;
        postCaseComment({ feedItemId: feedId, text: feedItem.commentInput })
            .then(newComment => {
                // Format the returned comment date before inserting
                const formattedComment = { ...newComment, createdDate: this.formatFeedDate(newComment.createdDate) };
                this.feeds = this.feeds.map(f => {
                    if (f.id === feedId) {
                        return {
                            ...f,
                            commentInput: '',
                            comments: [...(f.comments || []), formattedComment]
                        };
                    }
                    return f;
                });
                this.applyFeedFilter();
                this.isSavingComment = false;
            })
            .catch(error => {
                console.error('Error posting comment:', error);
                this.isSavingComment = false;
            });
    }

    handleCommentKeyPress(event) {
        if (event.key === 'Enter') {
            this.handleCommentSubmit(event);
        }
    }

    // Likes toggler
    // Focuses the inline comment input for a feed item
    handleFocusComment(event) {
        const feedId = event.currentTarget.dataset.id;
        const input = this.template.querySelector(`input[data-id="${feedId}"]`);
        if (input) {
            input.focus();
        }
    }

    formatFeedDate(dateString) {
        if (!dateString) return '';
        try {
            const d = new Date(dateString);
            const now = new Date();
            const diffMs = now - d;
            
            // Only use relative time if the date is in the past and within 24 hours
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
            
            // Otherwise absolute format: e.g. June 24, 2026 at 7:15 AM
            const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
            const month = months[d.getMonth()];
            const day = d.getDate();
            const year = d.getFullYear();
            let hours = d.getHours();
            const minutes = d.getMinutes().toString().padStart(2, '0');
            const ampm = hours >= 12 ? 'PM' : 'AM';
            hours = hours % 12;
            hours = hours ? hours : 12; // the hour '0' should be '12'
            return `${month} ${day}, ${year} at ${hours}:${minutes} ${ampm}`;
        } catch (e) {
            return dateString;
        }
    }

    injectPrintStyles() {
        const style = document.createElement('style');
        style.innerText = `
            /* Hide Experience Cloud/Community standard headers, footers, sidebars, and navigation wrapper */
            .siteforceHeader, .siteforceFooter, .globalHeaderBar, .globalFooter,
            header, footer, .header, .footer, .community-header, .community-footer,
            .themeHeader, .themeFooter, .themeLayoutHeader, .themeLayoutFooter,
            .comm-navigation, .comm-nav, .cb-section_header, .cb-section_footer,
            .slds-global-header_container, .siteforceNavbar {
                display: none !important;
            }
            body {
                background-color: #ffffff !important;
                background: #ffffff !important;
            }
            .siteforceServiceBody {
                padding: 0 !important;
                margin: 0 !important;
            }
            /* Force all parent layout containers to take 100% width and remove padding/max-width constraints */
            .siteforceContentArea, .bodyContent, .mainContent, .comm-layout-column,
            .themeLayout, .themeContent, .cb-section, .cb-section_row, .cb-section_column,
            .slds-col, [class*="slds-size_"], [class*="slds-large-size_"],
            .slds-container_center, .slds-container_x-large, .content-center-1440 {
                width: 100% !important;
                max-width: 100% !important;
                min-width: 100% !important;
                padding: 0 !important;
                margin: 0 !important;
                flex: 0 0 100% !important;
                float: none !important;
                box-shadow: none !important;
                border: none !important;
                background: #ffffff !important;
            }

            /* Dedicated Print-media overrides for browser paper margins and parent column widths */
            @media print {
                html, body {
                    width: 100% !important;
                    min-width: 100% !important;
                    margin: 0 !important;
                    padding: 0 !important;
                    background: #ffffff !important;
                    overflow: visible !important;
                }
                /* Ensure all parent containers use block layout and do not restrict column scaling */
                .siteforceContentArea, .bodyContent, .mainContent, .comm-layout-column,
                .themeLayout, .themeContent, .cb-section, .cb-section_row, .cb-section_column,
                .slds-col, [class*="slds-size_"], [class*="slds-large-size_"],
                .slds-container_center, .slds-container_x-large, .content-center-1440 {
                    display: block !important;
                    width: 100% !important;
                    max-width: 100% !important;
                    min-width: 100% !important;
                    padding: 0 !important;
                    margin: 0 !important;
                    flex: none !important;
                    float: none !important;
                    box-shadow: none !important;
                    border: none !important;
                    background: #ffffff !important;
                    overflow: visible !important;
                }
                /* Force the LWC host component to absolute position so it completely ignores parent boundaries on paper */
                c-case-detail {
                    display: block !important;
                    width: 100% !important;
                    max-width: 100% !important;
                    position: absolute !important;
                    left: 0 !important;
                    top: 0 !important;
                    margin: 0 !important;
                    padding: 0 !important;
                }
                .print-container {
                    position: absolute !important;
                    left: 0 !important;
                    top: 0 !important;
                    width: 100% !important;
                    max-width: 100% !important;
                    padding: 0 !important;
                    margin: 0 !important;
                    box-sizing: border-box !important;
                }
            }
        `;
        document.head.appendChild(style);
    }

    handlePrintableView() {
        const url = new URL(window.location.href);
        url.searchParams.set('c__print', 'true');
        window.open(url.toString(), '_blank');
    }

    handlePrintPage() {
        window.print();
    }

    handleCloseWindow() {
        window.close();
    }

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
        const dropzone = event.currentTarget;
        if (!dropzone.classList.contains('drag-over')) {
            dropzone.classList.add('drag-over');
        }
    }

    handleDragEnter(event) {
        event.preventDefault();
        event.stopPropagation();
        const dropzone = event.currentTarget;
        if (!dropzone.classList.contains('drag-over')) {
            dropzone.classList.add('drag-over');
        }
    }

    handleDragLeave(event) {
        event.preventDefault();
        event.stopPropagation();
        const dropzone = event.currentTarget;
        dropzone.classList.remove('drag-over');
    }

    handleDrop(event) {
        event.preventDefault();
        event.stopPropagation();
        const dropzone = event.currentTarget;
        dropzone.classList.remove('drag-over');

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

            // Validate size (10MB)
            if (file.size > 10 * 1024 * 1024) {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'File Too Large',
                    message: `${file.name} exceeds the 10MB limit.`,
                    variant: 'error'
                }));
                continue;
            }

            // Check if file already added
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

    triggerDirectUpload() {
        const fileInput = this.template.querySelector('input.direct-file-input');
        if (fileInput) {
            fileInput.click();
        }
    }

    handleDirectUpload(event) {
        const files = event.target.files;
        if (!files || files.length === 0) return;

        const file = files[0];
        if (file.size > 10 * 1024 * 1024) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'File Too Large',
                message: `${file.name} exceeds the 10MB limit.`,
                variant: 'error'
            }));
            return;
        }

        this.isLoading = true;
        this.readFileAsBase64(file)
            .then(base64Data => {
                const payload = [{
                    name: file.name,
                    base64Data: base64Data
                }];
                return uploadFilesToCase({ caseId: this.caseId, files: payload });
            })
            .then(() => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'File uploaded and attached successfully.',
                    variant: 'success'
                }));
                return refreshApex(this.wiredCaseResult);
            })
            .catch(error => {
                console.error('Error uploading file:', error);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Upload Failed',
                    message: error.body ? error.body.message : 'An error occurred.',
                    variant: 'error'
                }));
            })
            .finally(() => {
                this.isLoading = false;
            });
    }
}