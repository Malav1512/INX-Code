import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getPortalCases from '@salesforce/apex/PartnerPortalCaseController.getPortalCases';
import getPortalCaseStats from '@salesforce/apex/PartnerPortalCaseController.getPortalCaseStats';
import closePortalCase from '@salesforce/apex/PartnerPortalCaseController.closePortalCase';
import getEndUserDashboardData from '@salesforce/apex/PartnerPortalDashboardController.getEndUserDashboardData';
import caseTicketIcon from '@salesforce/resourceUrl/caseTicketIcon';

export default class CaseManagement extends NavigationMixin(LightningElement) {
    ticketIcon = caseTicketIcon;
    @track cases = [];
    @track caseStats = [];
    @track filteredCases = [];
    @track searchKey = '';
    @track statusFilter = 'All Status';
    @track priorityFilter = 'All Priority';
    @track isLoading = true;
    @track currentPage = 1;
    @track isFeedbackModalOpen = false;
    @track selectedCaseNumber = '';
    @track isCloseModalOpen = false;
    @track selectedCaseId = '';
    @track isEndUser = false;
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

    
    @wire(getEndUserDashboardData)
    wiredEndUserData({ error, data }) {
        if (data) {
            this.isEndUser = data.isEndUser;
            if (this.isEndUser) {
                this.statusFilter = 'All Statuses';
                this.priorityFilter = 'All Priority';
            }
        } else if (error) {
            console.error('Error loading end user info:', error);
        }
    }
    
    @track showDropdown = false;
    @track pageSize = '10';
    _documentClickListenerAdded = false;
    _documentClickHandler = event => {
        const container = this.template.querySelector('.dropdown-container');
        if (!container) return;

        const path = event.composedPath ? event.composedPath() : null;
        const clickedInside = path
            ? path.includes(container)
            : (event.target && event.target.closest && event.target.closest('.dropdown-container'));

        if (!clickedInside) {
            this.showDropdown = false;
            this._removeDocumentClickListener();
        }
    };

    options = [
        { label: '10', value: '10' },
        { label: '15', value: '15' },
        { label: '20', value: '20' },
        { label: '25', value: '25' },
        { label: '50', value: '50' }
    ];
    statusOptions = ['All Status', 'New', 'Working', 'Escalated', 'Closed', 'Resolved', 'In Progress', 'Open'];
    priorityOptions = ['All Priority', 'High', 'Medium', 'Low'];
    severityOptions = ['All Severities', 'Critical', 'High', 'Medium', 'Low'];
    statusOptionsEndUser = ['All Statuses', 'New', 'Working', 'Escalated', 'Closed', 'Resolved', 'In Progress', 'Open', 'Escalated to Engineering'];

    getRelativeTime(dateString) {
        if (!dateString) return 'Updated recently';
        try {
            const date = new Date(dateString);
            const now = new Date();
            const diffMs = now - date;
            const diffMins = Math.floor(diffMs / 60000);
            if (diffMins < 1) return 'Updated just now';
            if (diffMins < 60) return `Updated ${diffMins} minutes ago`;
            const diffHours = Math.floor(diffMins / 60);
            if (diffHours < 24) {
                return `Updated ${diffHours} hour${diffHours > 1 ? 's' : ''} ago`;
            }
            const diffDays = Math.floor(diffHours / 24);
            return `Updated ${diffDays} day${diffDays > 1 ? 's' : ''} ago`;
        } catch (e) {
            return 'Updated recently';
        }
    }

    wiredStatsResponse;
    hasRefreshedStats = false;

    @wire(getPortalCaseStats)
    wiredStats(response) {
        this.wiredStatsResponse = response;
        const { error, data } = response;
        if (data) {
            this.caseStats = data;
            if (!this.hasRefreshedStats) {
                this.hasRefreshedStats = true;
                refreshApex(this.wiredStatsResponse);
            }
        } else if (error) {
            console.error('Error fetching case stats:', error);
        }
    }

    wiredCasesResponse;
    hasRefreshedCases = false;

    @wire(getPortalCases)
    wiredCases(response) {
        this.wiredCasesResponse = response;
        const { error, data } = response;
        if (data) {
            this.cases = data.map(c => {
                let displayPriority = c.priority || 'Medium';
                if (displayPriority === '3' || displayPriority === '1') displayPriority = 'Low';
                else if (displayPriority === '6' || displayPriority === '2') displayPriority = 'Medium';
                else if (displayPriority === '10' || displayPriority === '3') displayPriority = 'High';
                
                const priorityLower = displayPriority.toLowerCase();
                const statusLower = c.status?.toLowerCase().replace(/\s+/g, '-') || '';
                const slaLower = c.slaStatus?.toLowerCase().replace(/\s+/g, '-') || '';

                let displayNum = c.caseNumber;
                if (displayNum) {
                    const matches = displayNum.match(/\d+$/);
                    if (matches) {
                        const numStr = parseInt(matches[0], 10).toString();
                        displayNum = 'TKT-' + (numStr.length < 3 ? numStr.padStart(3, '0') : numStr);
                    }
                }

                let displayCategory = c.category;
                if (displayCategory === 'Problem') displayCategory = 'Technical Issue';
                else if (displayCategory === 'Feature Request') displayCategory = 'Feature Request';
                else if (displayCategory === 'Question') displayCategory = 'License Related';
                else if (displayCategory === 'Billing') displayCategory = 'Billing';
                else if (displayCategory === 'General' || displayCategory === 'General Inquiry') displayCategory = 'General Inquiry';

                return {
                    ...c,
                    priority: displayPriority,
                    category: displayCategory,
                    displayCaseNumber: displayNum,
                    priorityClass: `priority-badge priority-${priorityLower}`,
                    statusClass: `status-badge status-${statusLower}`,
                    slaClass: `sla-badge sla-${slaLower}`,
                    isClosed: c.status?.toLowerCase() === 'closed',
                    lastUpdatedText: this.getRelativeTime(c.lastModifiedDate)
                };
            });
            this.applyFilters();

            // Force refresh once on load to guarantee we show newly submitted cases
            if (!this.hasRefreshedCases) {
                this.hasRefreshedCases = true;
                this.isLoading = true;
                refreshApex(this.wiredCasesResponse)
                    .finally(() => {
                        this.isLoading = false;
                    });
            } else {
                this.isLoading = false;
            }
        } else if (error) {
            this.isLoading = false;
            console.error('Error fetching cases:', error);
        }
    }

    handleCreateCase() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Create_Case__c'
            }
        });
    }

    handleCaseClick(event) {
        const caseId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Case_Detail__c'
            },
            state: {
                c__caseId: caseId
            }
        });
    }

    handleStatusChange(event) {
        this.statusFilter = event.detail.value;
        this.currentPage = 1;
        this.applyFilters();
    }

    handlePriorityChange(event) {
        this.priorityFilter = event.detail.value;
        this.currentPage = 1;
        this.applyFilters();
    }

    handleSearch(event) {
        this.searchKey = event.target.value.toLowerCase();
        this.currentPage = 1;
        this.applyFilters();
    }

    handlePageSizeChange(event) {
        // event.detail.value comes as string from c-custom-dropdown
        console.log('Page size change event:',  event.currentTarget.dataset.value);
        const newSize = parseInt( event.currentTarget.dataset.value, 10);
            this.pageSize = newSize;
            this.currentPage = 1;
        this.showDropdown = false;
        this._removeDocumentClickListener();
    }

    get pageSizeValue() {
        return String(this.pageSize);
    }

    applyFilters() {
        this.filteredCases = this.cases.filter(c => {
            const matchesStatus = this.statusFilter === 'All Status' || this.statusFilter === 'All Statuses' || 
                (c.status && c.status.toLowerCase() === this.statusFilter.toLowerCase()) ||
                (this.statusFilter === 'In Progress' && c.status && (c.status.toLowerCase() === 'working' || c.status.toLowerCase() === 'in progress'));
            
            const matchesPriority = this.priorityFilter === 'All Priority' || this.priorityFilter === 'All Severities' || 
                (c.priority && c.priority.toLowerCase() === this.priorityFilter.toLowerCase());
            
            const matchesSearch = !this.searchKey || 
                (c.caseNumber && c.caseNumber.toLowerCase().includes(this.searchKey)) ||
                (c.subject && c.subject.toLowerCase().includes(this.searchKey)) ||
                (c.customer && c.customer.toLowerCase().includes(this.searchKey)) ||
                (c.server && c.server.toLowerCase().includes(this.searchKey));

            return matchesStatus && matchesPriority && matchesSearch;
        });
    }

    // Pagination Getters
    get totalCasesCount() {
        return this.filteredCases.length;
    }

    get paginatedCases() {
        const start = (this.currentPage - 1) * this.pageSize;
        const end = this.currentPage * this.pageSize;
        return this.filteredCases.slice(start, end);
    }

    get totalPages() {
        return Math.ceil(this.filteredCases.length / this.pageSize) || 1;
    }

    get showingStart() {
        if (this.filteredCases.length === 0) return 0;
        return (this.currentPage - 1) * this.pageSize + 1;
    }

    get showingEnd() {
        return Math.min(this.currentPage * this.pageSize, this.filteredCases.length);
    }

    get isFirstPage() {
        return this.currentPage <= 1;
    }

    get isLastPage() {
        return this.currentPage >= this.totalPages;
    }

    get pageNumbers() {
        const pages = [];
        for (let i = 1; i <= this.totalPages; i++) {
            pages.push({
                number: i,
                className: i === this.currentPage ? 'page-btn active' : 'page-btn'
            });
        }
        return pages;
    }

    // Pagination Event Handlers
    handlePrevious() {
        if (this.currentPage > 1) {
            this.currentPage--;
        }
    }

    handleNext() {
        if (this.currentPage < this.totalPages) {
            this.currentPage++;
        }
    }

    handlePageClick(event) {
        const pageNum = parseInt(event.currentTarget.dataset.page, 10);
        if (pageNum >= 1 && pageNum <= this.totalPages) {
            this.currentPage = pageNum;
        }
    }

    handleOpenFeedback(event) {
        this.selectedCaseNumber = event.currentTarget.dataset.caseNumber;
        this.isFeedbackModalOpen = true;
    }

    handleCloseFeedback() {
        this.isFeedbackModalOpen = false;
        this.selectedCaseNumber = '';
    }

    handleOpenCloseModal(event) {
        this.selectedCaseId = event.currentTarget.dataset.id;
        this.selectedCaseNumber = event.currentTarget.dataset.caseNumber;
        this.closeReason = '';
        this.closeComment = '';
        this.isCloseModalOpen = true;
    }

    handleCloseCloseModal() {
        this.isCloseModalOpen = false;
        this.selectedCaseId = '';
        this.selectedCaseNumber = '';
    }

    handleConfirmCloseCase() {
        if (!this.closeReason) {
            alert('Please select a reason for closing the case.');
            return;
        }
        
        this.isLoading = true;
        const caseId = this.selectedCaseId;

        closePortalCase({ caseId: caseId, reason: this.closeReason, comment: this.closeComment })
            .then(() => {
                this.isCloseModalOpen = false;
                this.isFeedbackModalOpen = true; // Open the feedback modal automatically
                return refreshApex(this.wiredCasesResponse);
            })
            .then(() => {
                if (this.wiredStatsResponse) {
                    return refreshApex(this.wiredStatsResponse);
                }
            })
            .catch(error => {
                console.error('Error closing case:', error);
                alert('Failed to close case: ' + (error.body ? error.body.message : error.message));
            })
            .finally(() => {
                this.isLoading = false;
            });
    }


    toggleDropdown() {
        this.showDropdown = !this.showDropdown;
        if (this.showDropdown) {
            setTimeout(() => this._addDocumentClickListener(), 0);
        } else {
            this._removeDocumentClickListener();
        }
    }

    handleDropdownClick(event) {
        event.stopPropagation();
    }

    _addDocumentClickListener() {
        if (!this._documentClickListenerAdded) {
            document.addEventListener('click', this._documentClickHandler);
            this._documentClickListenerAdded = true;
        }
    }

    _removeDocumentClickListener() {
        if (this._documentClickListenerAdded) {
            document.removeEventListener('click', this._documentClickHandler);
            this._documentClickListenerAdded = false;
        }
    }

    disconnectedCallback() {
        this._removeDocumentClickListener();
    }
}