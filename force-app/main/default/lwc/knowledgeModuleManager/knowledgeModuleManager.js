import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import saveModule from '@salesforce/apex/CMSModuleController.saveModule';
import deleteModule from '@salesforce/apex/CMSModuleController.deleteModule';
import reorderModules from '@salesforce/apex/CMSModuleController.reorderModules';
import getPartnerUsers from '@salesforce/apex/CMSContentController.getPartnerUsers';

import { FEATURE_ICON_OPTIONS, resolveFeatureIconUrl } from 'c/featureIcons';

export default class KnowledgeModuleManager extends LightningElement {
    @api modules = [];

    @track isModalOpen = false;
    @track isSaving = false;
    @track modalData = {};
    @track isEditMode = false;
    @track dragStartIndex = null;
    @track partnerUsers = [];
    @track isLoadingUsers = false;

    connectedCallback() {
        this.loadPartnerUsers();
    }

    loadPartnerUsers() {
        this.isLoadingUsers = true;
        getPartnerUsers()
            .then(result => {
                this.partnerUsers = result.map(u => ({ label: u.Name, value: u.Id }));
                this.isLoadingUsers = false;
            })
            .catch(error => {
                console.error('Error loading partner users:', error);
                this.isLoadingUsers = false;
            });
    }

    get orderedModules() {
        return [...this.modules]
            .sort((a, b) => (a.Sequence__c || 0) - (b.Sequence__c || 0))
            .map(mod => {
                const isActive = mod.Active__c;
                
                let customIconUrl = resolveFeatureIconUrl(mod.Icon__c);
                let isCustomIcon = true;

                return {
                    ...mod,
                    cardClass: isActive ? 'module-card active-card' : 'module-card inactive-card',
                    iconCircleClass: `icon-circle ${mod.Icon_Color__c || 'icon-orange'}`,
                    isCustomIcon: isCustomIcon,
                    customIconUrl: customIconUrl
                };
            });
    }



    get modalTitle() {
        return this.isEditMode ? 'Edit Module' : 'Create Module';
    }

    get iconOptions() {
        return FEATURE_ICON_OPTIONS;
    }

    get selectedIconUrl() {
        return resolveFeatureIconUrl(this.modalData.Icon__c);
    }

    get iconColorOptions() {
        return [
            { label: 'Orange', value: 'icon-orange' },
            { label: 'Blue', value: 'icon-blue' },
            { label: 'Purple', value: 'icon-purple' },
            { label: 'Green', value: 'icon-green' },
            { label: 'Red', value: 'icon-red' },
            { label: 'Teal', value: 'icon-teal' }
        ];
    }

    get themeColorOptions() {
        return [
            { label: 'Orange', value: 'orange' },
            { label: 'Blue', value: 'blue' },
            { label: 'Purple', value: 'purple' },
            { label: 'Green', value: 'green' },
            { label: 'Red', value: 'red' },
            { label: 'Teal', value: 'teal' }
        ];
    }

    get layoutTypeOptions() {
        return [
            { label: 'Feature Descriptions', value: 'feature-descriptions' },
            { label: 'Videos', value: 'videos' },
            { label: 'FAQs', value: 'faqs' },
            { label: 'Downloads', value: 'downloads' },
            { label: 'Policies', value: 'policies' },
            { label: 'User Manual', value: 'user-manual' }
        ];
    }

    get visibilityRoleOptions() {
        const baseOptions = [
            { label: 'All', value: 'All' },
            { label: 'Admin', value: 'Admin' }
        ];
        return [...baseOptions, ...this.partnerUsers];
    }

    get selectedVisibilityRoles() {
        if (!this.modalData.Visibility_Role__c) {
            return [];
        }
        return this.modalData.Visibility_Role__c.split(',').map(val => val.trim());
    }

    // Drag and Drop Handlers
    handleDragStart(event) {
        this.dragStartIndex = event.currentTarget.dataset.index;
        event.currentTarget.classList.add('dragging');
        event.dataTransfer.effectAllowed = 'move';
        event.dataTransfer.setData('text/plain', event.currentTarget.dataset.id);
    }

    handleDragEnd(event) {
        event.currentTarget.classList.remove('dragging');
    }

    handleDragOver(event) {
        event.preventDefault();
        event.dataTransfer.dropEffect = 'move';
    }

    handleDrop(event) {
        event.preventDefault();
        const draggedId = event.dataTransfer.getData('text/plain');
        const dropCard = event.target.closest('[draggable="true"]');
        if (!dropCard) return;
        
        const dropIndex = dropCard.dataset.index;
        if (this.dragStartIndex === null || this.dragStartIndex === dropIndex) return;

        let list = [...this.orderedModules];
        const draggedItem = list.splice(this.dragStartIndex, 1)[0];
        list.splice(dropIndex, 0, draggedItem);

        const orderedIds = list.map(item => item.Id);
        
        // Optimistic UI Update
        this.dispatchEvent(new CustomEvent('reorder', {
            detail: list
        }));

        reorderModules({ orderedIds })
            .then(() => {
                this.showToast('Success', 'Module order updated', 'success');
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to update order: ' + error.body.message, 'error');
                this.dispatchEvent(new CustomEvent('refresh'));
            });
    }

    // Active Toggle Handler
    handleActiveToggle(event) {
        const moduleId = event.target.dataset.id;
        const isActive = event.target.checked;
        const originalModule = this.modules.find(m => m.Id === moduleId);
        
        if (originalModule) {
            const updatedModule = { ...originalModule, Active__c: isActive };
            saveModule({ module: updatedModule })
                .then(() => {
                    this.showToast('Success', `${updatedModule.Name} active status updated`, 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to update status: ' + error.body.message, 'error');
                    event.target.checked = !isActive; // revert UI
                });
        }
    }

    // Modal Action Handlers
    handleNewModule() {
        this.isEditMode = false;
        this.modalData = {
            Name: '',
            API_Name: '',
            Subtitle__c: '',
            Description__c: '',
            Icon__c: 'kb_feature',
            Icon_Color__c: 'icon-orange',
            Theme_Color__c: 'orange',
            Layout_Type__c: 'feature-descriptions',
            Visibility_Role__c: 'All',
            Active__c: true,
            Sequence__c: this.modules.length + 1
        };
        this.isModalOpen = true;
    }

    handleEditModule(event) {
        this.isEditMode = true;
        const moduleId = event.target.dataset.id;
        const originalModule = this.modules.find(m => m.Id === moduleId);
        if (originalModule) {
            this.modalData = { ...originalModule };
            this.isModalOpen = true;
        }
    }

    handleDeleteModule(event) {
        const moduleId = event.target.dataset.id;
        const originalModule = this.modules.find(m => m.Id === moduleId);
        
        if (confirm(`Are you sure you want to delete module "${originalModule.Name}"? This will delete the module definition.`)) {
            deleteModule({ moduleId })
                .then(() => {
                    this.showToast('Success', 'Module deleted successfully', 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to delete module: ' + error.body.message, 'error');
                });
        }
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;
        const val = event.detail !== undefined && event.detail.value !== undefined ? event.detail.value : event.target.value;
        this.modalData = { ...this.modalData, [field]: val };
    }

    handleVisibilityRoleChange(event) {
        const selectedValues = event.detail.value;
        this.modalData = { ...this.modalData, Visibility_Role__c: selectedValues.join(',') };
    }

    closeModal() {
        this.isModalOpen = false;
    }

    handleSave() {
        const allValid = [
            ...this.template.querySelectorAll('lightning-input'),
            ...this.template.querySelectorAll('lightning-textarea'),
            ...this.template.querySelectorAll('lightning-combobox'),
            ...this.template.querySelectorAll('lightning-dual-listbox')
        ].reduce((validSoFar, inputCmp) => {
            inputCmp.reportValidity();
            return validSoFar && inputCmp.checkValidity();
        }, true);

        if (!allValid) {
            this.showToast('Warning', 'Please fill in all required fields.', 'warning');
            return;
        }

        this.isSaving = true;
        saveModule({ module: this.modalData })
            .then(() => {
                this.showToast('Success', 'Module saved successfully', 'success');
                this.isModalOpen = false;
                this.isSaving = false;
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to save module: ' + error.body.message, 'error');
                this.isSaving = false;
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}