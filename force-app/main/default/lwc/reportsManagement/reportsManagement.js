import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getReports from '@salesforce/apex/ReportsController.getReports';
import getPartnerAccountId from '@salesforce/apex/ReportsController.getPartnerAccountId';

export default class ReportsManagement extends NavigationMixin(LightningElement) {
    @track selectedCategory = 'folder_cases';
    @track searchKey = '';
    @track reportsList = [];
    @track selectedFolder = null;
    @track partnerAccountId = null;
    error;

    @wire(getPartnerAccountId)
    wiredPartnerAccountId({ error, data }) {
        if (data) {
            this.partnerAccountId = data;
        } else if (error) {
            console.error('Error fetching partner account ID:', error);
        }
    }

    @wire(getReports)
    wiredReports({ error, data }) {
        if (data) {
            this.reportsList = data;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            console.error('Error loading reports:', error);
        }
    }

    // Getters for Dynamic Sidebar Selection Classes
    get casesFolderClass() {
        return this.selectedCategory === 'folder_cases' ? 'nav-item active' : 'nav-item';
    }

    get serverFolderClass() {
        return this.selectedCategory === 'folder_server' ? 'nav-item active' : 'nav-item';
    }

    get devicesFolderClass() {
        return this.selectedCategory === 'folder_devices' ? 'nav-item active' : 'nav-item';
    }

    get licenseFolderClass() {
        return this.selectedCategory === 'folder_license' ? 'nav-item active' : 'nav-item';
    }

    // Getters for Dynamic Titles
    get pageTitle() {
        switch (this.selectedCategory) {
            case 'folder_cases': return 'Cases Reports';
            case 'folder_server': return 'Server Reports';
            case 'folder_devices': return 'Devices Reports';
            case 'folder_license': return 'License Reports';
            default: return 'Reports';
        }
    }

    get nameColumnHeader() {
        return 'Report Name';
    }

    get searchPlaceholder() {
        return 'Search reports...';
    }

    get pageSubtitle() {
        const count = this.filteredItems.length;
        return count === 1 ? '1 item' : `${count} items`;
    }

    get parentFolderCategoryName() {
        return 'Folders';
    }

    // Compute active items based on active sidebar tab and search query
    get filteredItems() {
        let items = [];

        // 1. Sidebar Tab filter
        if (this.selectedCategory === 'folder_cases') {
            items = this.reportsList.filter(r => r.name && r.name.toLowerCase().includes('case'));
        } else if (this.selectedCategory === 'folder_server') {
            items = this.reportsList.filter(r => r.name && r.name.toLowerCase().includes('server'));
        } else if (this.selectedCategory === 'folder_devices') {
            items = this.reportsList.filter(r => r.name && r.name.toLowerCase().includes('device'));
        } else if (this.selectedCategory === 'folder_license') {
            items = this.reportsList.filter(r => r.name && r.name.toLowerCase().includes('license'));
        } else {
            items = [...this.reportsList];
        }

        // 2. Search key filter
        if (this.searchKey) {
            const key = this.searchKey.toLowerCase();
            items = items.filter(item => 
                (item.name && item.name.toLowerCase().includes(key)) ||
                (item.description && item.description.toLowerCase().includes(key)) ||
                (item.createdBy && item.createdBy.toLowerCase().includes(key))
            );
        }

        return items.map(item => ({
            ...item,
            iconName: item.isFolder ? 'doctype:folder' : 'doctype:excel_x',
            rowClass: item.isFolder ? 'folder-row' : 'report-row',
            itemType: item.isFolder ? 'folder' : 'report'
        }));
    }

    get hasItems() {
        return this.filteredItems.length > 0;
    }

    // Actions
    handleCategorySelect(event) {
        event.preventDefault();
        event.stopPropagation();
        const category = event.currentTarget.dataset.category;
        console.log('Category selected:', category);
        this.selectedCategory = category;
        this.selectedFolder = null; // Clear selected folder context when selecting a category
    }

    handleSearchChange(event) {
        this.searchKey = event.target.value;
    }

    handleBackToFolders(event) {
        event.preventDefault();
        this.selectedFolder = null;
    }

    navigateToReport(id, reportName) {
        let navState = {
            c__reportId: id,
            c__reportName: reportName
        };
        if (this.partnerAccountId) {
            navState.fv0 = this.partnerAccountId;
        }

        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Report_View__c'
            },
            state: navState
        });
    }

    handleRowClick(event) {
        const id = event.currentTarget.dataset.id;
        const isFolder = event.currentTarget.dataset.type === 'folder';

        if (isFolder) {
            const folderName = event.currentTarget.dataset.name;
            this.selectedFolder = folderName;
            this.searchKey = ''; // Clear search when drilling down into folder
        } else {
            event.preventDefault();
            const reportName = event.currentTarget.dataset.name;
            this.navigateToReport(id, reportName);
        }
    }

    handleActionSelect(event) {
        event.stopPropagation();
        const actionValue = event.detail.value;
        const id = event.currentTarget.dataset.id;
        const name = event.currentTarget.dataset.name;
        const type = event.currentTarget.dataset.type;

        if (actionValue === 'run') {
            this.navigateToReport(id, name);
        } else {
            const variant = actionValue === 'delete' ? 'error' : 'success';
            const toastEvent = new ShowToastEvent({
                title: 'Action Triggered',
                message: `Successfully triggered action "${actionValue.toUpperCase()}" for ${type}: "${name}".`,
                variant: variant
            });
            this.dispatchEvent(toastEvent);
        }
    }
}
