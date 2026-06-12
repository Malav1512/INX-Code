import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import USER_ID from '@salesforce/user/Id';
import saveArticle from '@salesforce/apex/CMSContentController.saveArticle';
import deleteArticle from '@salesforce/apex/CMSContentController.deleteArticle';
import cloneArticle from '@salesforce/apex/CMSContentController.cloneArticle';
import reorderArticles from '@salesforce/apex/CMSContentController.reorderArticles';
import getPartnerUsers from '@salesforce/apex/CMSContentController.getPartnerUsers';
import getPublicFileUrl from '@salesforce/apex/CMSContentController.getPublicFileUrl';
import { FEATURE_ICON_OPTIONS, resolveFeatureIconLabel, resolveFeatureIconUrl } from 'c/featureIcons';

export default class KnowledgeContentManager extends LightningElement {
    currentUserId = USER_ID;
    
    @api moduleId;
    @api layoutType;
    @api modules = [];
    @api categories = [];
    @api articles = [];

    @track selectedCategoryFilter = 'all';
    @track searchTerm = '';

    @track isModalOpen = false;
    @track isSaving = false;
    @track modalData = {};
    @track isEditMode = false;
    @track dragStartIndex = null;
    @track dragStartCatId = null;
    @track selectedParentCategoryId = '';
    @track selectedSubCategoryId = '';
    @track partnerUsers = [];
    @track isLoadingUsers = false;
    @track subDocuments = [];

    connectedCallback() {
        this.loadPartnerUsers();
    }

    get audienceOptions() {
        return [
            { label: 'Guest User (Everyone)', value: 'Guest' },
            { label: 'Logged In User (Restrictable)', value: 'Logged In' }
        ];
    }

    get articleAudience() {
        return this.modalData.Audience__c || 'Guest';
    }

    get showUserSelection() {
        return this.articleAudience === 'Logged In';
    }

    get currentLayoutType() {
        if (this.layoutType) {
            return this.layoutType;
        }
        if (this.moduleId) {
            const searchId = this.moduleId.substring(0, 15);
            const activeMod = this.modules.find(m => m.Id && m.Id.substring(0, 15) === searchId);
            if (activeMod) {
                return activeMod.Layout_Type__c;
            }
        }
        if (this.modalData && this.modalData.Module__c) {
            const searchId = this.modalData.Module__c.substring(0, 15);
            const mod = this.modules.find(m => m.Id && m.Id.substring(0, 15) === searchId);
            if (mod) {
                return mod.Layout_Type__c;
            }
        }
        return 'feature-descriptions';
    }

    get isPoliciesLayout() {
        return this.currentLayoutType === 'policies';
    }

    get isVideoLayout() {
        return this.currentLayoutType === 'videos';
    }

    get isDownloadsLayout() {
        return this.currentLayoutType === 'downloads';
    }

    get isFeatureDescriptionsLayout() {
        return this.currentLayoutType === 'feature-descriptions';
    }

    get isUserManualLayout() {
        return this.currentLayoutType === 'user-manual';
    }

    get showReleaseDateField() {
        return this.isVideoLayout;
    }

    get showMediaTab() {
        const type = this.currentLayoutType;
        return type !== 'faqs' && type !== 'policies' && type !== 'feature-descriptions';
    }

    get showVersioningTab() {
        return this.currentLayoutType === 'downloads';
    }

    get showFeatureIconField() {
        return this.currentLayoutType === 'feature-descriptions';
    }

    get showRichTextBody() {
        const type = this.currentLayoutType;
        return type !== 'videos' && type !== 'feature-descriptions';
    }

    get showSubtitleField() {
        return !this.isFaqLayout && !this.isPoliciesLayout && !this.isVideoLayout && !this.isDownloadsLayout;
    }

    get showItemTypeField() {
        return !this.isFaqLayout && !this.isPoliciesLayout && !this.isVideoLayout && !this.isDownloadsLayout && !this.isFeatureDescriptionsLayout && !this.isUserManualLayout;
    }

    get showVisibilityRolesField() {
        return !this.isFaqLayout && !this.isPoliciesLayout && !this.isVideoLayout && !this.isDownloadsLayout && !this.isFeatureDescriptionsLayout && !this.isUserManualLayout;
    }

    get showIsQuickLinkField() {
        return !this.isFaqLayout && !this.isPoliciesLayout && !this.isVideoLayout && !this.isDownloadsLayout && !this.isFeatureDescriptionsLayout;
    }

    get showFeaturedToggle() {
        return !this.isPoliciesLayout && !this.isFaqLayout && !this.isVideoLayout && !this.isDownloadsLayout && !this.isFeatureDescriptionsLayout && !this.isUserManualLayout;
    }

    get showSubCategoryField() {
        return !this.isFaqLayout && !this.isPoliciesLayout && !this.isVideoLayout && !this.isUserManualLayout;
    }

    get showSearchKeywordsField() {
        return !this.isPoliciesLayout && !this.isFaqLayout && !this.isVideoLayout && !this.isDownloadsLayout && !this.isFeatureDescriptionsLayout && !this.isUserManualLayout;
    }

    get showVersionField() {
        return !this.isDownloadsLayout;
    }

    get showDownloadButtonLabelField() {
        return !this.isDownloadsLayout;
    }

    get showSecondaryActionFields() {
        return !this.isDownloadsLayout;
    }

    get publishTabLabel() {
        return this.showRichTextBody ? 'Content & Settings' : 'Publish Settings';
    }

    get publishToggleClass() {
        return this.isFaqLayout 
            ? 'slds-col slds-size_1-of-2 slds-m-bottom_small' 
            : 'slds-col slds-size_1-of-2 slds-m-bottom_small slds-p-top_large';
    }

    get showSubDocumentsTab() {
        return this.currentLayoutType === 'feature-descriptions';
    }

    get showVideoFields() {
        const type = this.currentLayoutType;
        return type === 'videos' || type === 'feature-descriptions' || type === 'policies';
    }

    get showFileFields() {
        const type = this.currentLayoutType;
        return type === 'downloads' || type === 'feature-descriptions' || type === 'policies';
    }

    get showExternalLinkField() {
        return this.currentLayoutType !== 'videos' && this.currentLayoutType !== 'faqs' && this.currentLayoutType !== 'downloads';
    }

    get showThumbnailField() {
        const type = this.currentLayoutType;
        return type === 'videos' || type === 'feature-descriptions' || type === 'policies' || type === 'downloads';
    }

    get isFaqLayout() {
        return this.currentLayoutType === 'faqs';
    }

    get iconOptions() {
        return FEATURE_ICON_OPTIONS;
    }

    get selectedIconValue() {
        return this.modalData.Icon__c || 'general';
    }

    get selectedIconUrl() {
        return resolveFeatureIconUrl(this.selectedIconValue);
    }

    get selectedIconLabel() {
        return resolveFeatureIconLabel(this.selectedIconValue);
    }

    get titleLabel() {
        return this.isFaqLayout ? 'Question' : 'Title';
    }

    get contentLabel() {
        if (this.isFaqLayout) {
            return 'Answer';
        }
        if (this.currentLayoutType === 'downloads') {
            return "What's New / Release Notes";
        }
        return 'Article Content / Body';
    }

    loadPartnerUsers() {
        this.isLoadingUsers = true;
        getPartnerUsers()
            .then(result => {
                this.partnerUsers = result.map(u => ({
                    ...u,
                    isSelected: true
                }));
                this.isLoadingUsers = false;
            })
            .catch(error => {
                console.error('Error loading partner users:', error);
                this.isLoadingUsers = false;
            });
    }

    prepareUserSelection() {
        const restrictedStr = this.modalData.Restricted_Users__c || '';
        const restrictedIds = restrictedStr.split(',').map(id => id.trim().substring(0, 15));
        
        this.partnerUsers = this.partnerUsers.map(user => {
            const user15 = user.Id.substring(0, 15);
            const isRestricted = restrictedStr ? restrictedIds.includes(user15) : false;
            return {
                ...user,
                isSelected: !isRestricted
            };
        });
    }

    handleAudienceChange(event) {
        const val = event.target.value;
        this.modalData = { ...this.modalData, Audience__c: val };
        if (val === 'Guest') {
            this.modalData.Restricted_Users__c = '';
        }
        this.prepareUserSelection();
    }

    handleUserCheckboxChange(event) {
        const userId = event.target.dataset.userId;
        const isChecked = event.target.checked;
        
        this.partnerUsers = this.partnerUsers.map(user => {
            if (user.Id === userId) {
                return { ...user, isSelected: isChecked };
            }
            return user;
        });
        
        const restrictedIds = this.partnerUsers
            .filter(user => !user.isSelected)
            .map(user => user.Id);
        this.modalData.Restricted_Users__c = restrictedIds.join(',');
    }

    // Filters computing
    get filteredCategories() {
        if (!this.moduleId) return [];
        const searchId = this.moduleId.substring(0, 15);
        return this.categories.filter(cat => cat.Module__c && cat.Module__c.substring(0, 15) === searchId);
    }

    get filteredArticles() {
        if (!this.moduleId) return [];
        const searchId = this.moduleId.substring(0, 15);
        let list = this.articles.filter(art => art.Module__c && art.Module__c.substring(0, 15) === searchId);

        // Filter by category dropdown
        if (this.selectedCategoryFilter && this.selectedCategoryFilter !== 'all') {
            list = list.filter(art => art.Category__c === this.selectedCategoryFilter);
        }

        // Filter by search term
        if (this.searchTerm) {
            const query = this.searchTerm.toLowerCase();
            list = list.filter(art => {
                return (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                       (art.Subtitle__c && art.Subtitle__c.toLowerCase().includes(query)) ||
                       (art.Tags__c && art.Tags__c.toLowerCase().includes(query)) ||
                       (art.Content__c && art.Content__c.toLowerCase().includes(query)) ||
                       (art.Item_Type__c && art.Item_Type__c.toLowerCase().includes(query));
            });
        }

        return list;
    }

    get hasArticles() {
        return this.filteredArticles.length > 0;
    }

    // Grouping articles by Category for display & Drag and drop
    get groupedArticles() {
        const groupsMap = new Map();
        
        // Ensure all categories in this module have an entry first
        this.filteredCategories.forEach(cat => {
            let displayName = cat.Name;
            if (cat.Parent_Category__c) {
                const parent = this.categories.find(c => c.Id === cat.Parent_Category__c);
                if (parent) {
                    displayName = parent.Name + ' > ' + cat.Name;
                }
            }
            groupsMap.set(cat.Id, {
                categoryId: cat.Id,
                categoryName: displayName,
                articles: []
            });
        });

        // Add 'unassigned' block if there are articles without category
        const unassignedArticles = this.filteredArticles.filter(art => !art.Category__c);
        if (unassignedArticles.length > 0) {
            groupsMap.set('unassigned', {
                categoryId: 'unassigned',
                categoryName: 'Unassigned Articles',
                articles: []
            });
        }

        // Distribute articles into groups
        const sortedArticles = [...this.filteredArticles].sort((a, b) => (a.Sort_Order__c || 0) - (b.Sort_Order__c || 0));
        sortedArticles.forEach(art => {
            const catId = art.Category__c || 'unassigned';
            if (groupsMap.has(catId)) {
                let formattedDate = '';
                if (art.LastModifiedDate) {
                    formattedDate = new Date(art.LastModifiedDate).toLocaleDateString('en-US', {
                        year: 'numeric',
                        month: 'short',
                        day: 'numeric'
                    });
                }
                
                groupsMap.get(catId).articles.push({
                    ...art,
                    formattedDate,
                    cardClass: art.Published__c ? 'article-card published-card' : 'article-card draft-card',
                    statusClass: art.Published__c ? 'status-badge status-published' : 'status-badge status-draft',
                    statusLabel: art.Published__c ? 'Published' : 'Draft'
                });
            }
        });

        // Return array of groups that have at least one article or belong to the category list
        return Array.from(groupsMap.values()).filter(group => group.articles.length > 0 || group.categoryId !== 'unassigned');
    }

    // Dropdown options
    get categoryFilterOptions() {
        const options = [{ label: 'All Categories', value: 'all' }];
        this.filteredCategories.forEach(cat => {
            let label = cat.Name;
            if (cat.Parent_Category__c) {
                const parent = this.categories.find(c => c.Id === cat.Parent_Category__c);
                if (parent) {
                    label = parent.Name + ' > ' + cat.Name;
                }
            }
            options.push({ label: label, value: cat.Id });
        });
        return options;
    }

    get parentCategorySelectOptions() {
        return this.filteredCategories
            .filter(cat => !cat.Parent_Category__c)
            .map(cat => ({
                label: cat.Name,
                value: cat.Id
            }));
    }

    get subCategorySelectOptions() {
        const options = [{ label: '-- None --', value: '' }];
        if (this.selectedParentCategoryId) {
            this.filteredCategories
                .filter(cat => cat.Parent_Category__c === this.selectedParentCategoryId)
                .forEach(cat => {
                    options.push({ label: cat.Name, value: cat.Id });
                });
        }
        return options;
    }

    get isSubCategoryDisabled() {
        return !this.selectedParentCategoryId || 
            !this.filteredCategories.some(cat => cat.Parent_Category__c === this.selectedParentCategoryId);
    }

    get modalTitle() {
        return this.isEditMode ? 'Edit Article Details' : 'Create New Article';
    }

    // Filter handlers
    handleCategoryFilterChange(event) {
        this.selectedCategoryFilter = event.target.value;
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
    }

    // Drag and Drop
    handleDragStart(event) {
        this.dragStartIndex = event.currentTarget.dataset.index;
        this.dragStartCatId = event.currentTarget.dataset.catId;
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
        const dropCatId = dropCard.dataset.catId;

        // Sorting is only supported within the same category block
        if (this.dragStartCatId !== dropCatId) {
            this.showToast('Info', 'Drag and drop reordering is only supported within the same category.', 'info');
            return;
        }

        if (this.dragStartIndex === null || this.dragStartIndex === dropIndex) return;

        const group = this.groupedArticles.find(g => g.categoryId === dropCatId);
        if (!group) return;

        let groupArticles = [...group.articles];
        const draggedItem = groupArticles.splice(this.dragStartIndex, 1)[0];
        groupArticles.splice(dropIndex, 0, draggedItem);

        const orderedIds = groupArticles.map(item => item.Id);

        reorderArticles({ orderedIds })
            .then(() => {
                this.showToast('Success', 'Article order updated', 'success');
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to update order: ' + error.body.message, 'error');
            });
    }

    // CRUD
    handleNewArticle() {
        if (this.filteredCategories.length === 0) {
            this.showToast('Warning', 'Please create at least one category before adding articles.', 'warning');
            return;
        }

        this.selectedParentCategoryId = '';
        this.selectedSubCategoryId = '';
        const parentCats = this.parentCategorySelectOptions;
        if (parentCats.length > 0) {
            this.selectedParentCategoryId = parentCats[0].value;
        }

        let defaultItemType = 'Article';
        const layout = this.currentLayoutType;
        if (layout === 'faqs') {
            defaultItemType = 'FAQ';
        } else if (layout === 'videos') {
            defaultItemType = 'Video';
        } else if (layout === 'downloads') {
            defaultItemType = 'Download';
        } else if (layout === 'user-manual') {
            defaultItemType = 'User Manual';
        } else if (layout === 'policies') {
            defaultItemType = 'Policy';
        } else if (layout === 'feature-descriptions') {
            defaultItemType = 'Feature Description';
        }

        this.isEditMode = false;
        this.subDocuments = [];
        this.modalData = {
            Title__c: '',
            Subtitle__c: '',
            Module__c: this.moduleId,
            Category__c: this.selectedParentCategoryId,
            Item_Type__c: defaultItemType,
            Search_Keywords__c: '',
            Icon__c: layout === 'feature-descriptions' ? 'general' : '',
            Thumbnail_URL__c: '',
            Video_URL__c: '',
            File_URL__c: '',
            External_Link__c: '',
            Version__c: '',
            Release_Date__c: '',
            File_Size__c: '',
            File_Type__c: '',
            Download_Label__c: '',
            Secondary_Action_Label__c: '',
            Secondary_Action_URL__c: '',
            Content__c: '',
            Visibility_Role__c: 'All',
            Audience__c: 'Guest',
            Restricted_Users__c: '',
            Published__c: false,
            Featured__c: false,
            Is_Quick_Link__c: false,
            Sort_Order__c: this.filteredArticles.length + 1,
            Additional_Files__c: ''
        };
        this.prepareUserSelection();
        this.isModalOpen = true;
    }

    handleEditArticle(event) {
        this.isEditMode = true;
        const artId = event.target.dataset.id;
        const originalArticle = this.articles.find(a => a.Id === artId);
        if (originalArticle) {
            this.modalData = {
                ...originalArticle,
                Icon__c: originalArticle.Icon__c || (this.currentLayoutType === 'feature-descriptions' ? 'general' : '')
            };
            const catId = this.modalData.Category__c;
            const currentCat = this.categories.find(c => c.Id === catId);
            if (currentCat) {
                if (currentCat.Parent_Category__c) {
                    this.selectedParentCategoryId = currentCat.Parent_Category__c;
                    this.selectedSubCategoryId = currentCat.Id;
                } else {
                    this.selectedParentCategoryId = currentCat.Id;
                    this.selectedSubCategoryId = '';
                }
            } else {
                this.selectedParentCategoryId = '';
                this.selectedSubCategoryId = '';
            }

            if (originalArticle.Additional_Files__c) {
                try {
                    this.subDocuments = JSON.parse(originalArticle.Additional_Files__c);
                } catch (e) {
                    this.subDocuments = [];
                }
            } else {
                this.subDocuments = [];
            }

            this.prepareUserSelection();
            this.isModalOpen = true;
        }
    }

    handleCloneArticle(event) {
        const artId = event.target.dataset.id;
        cloneArticle({ articleId: artId })
            .then(() => {
                this.showToast('Success', 'Article cloned successfully (Saved as draft)', 'success');
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to clone article: ' + error.body.message, 'error');
            });
    }

    handleDeleteArticle(event) {
        const artId = event.target.dataset.id;
        const originalArticle = this.articles.find(a => a.Id === artId);

        if (confirm(`Are you sure you want to delete article "${originalArticle.Title__c}"?`)) {
            deleteArticle({ articleId: artId })
                .then(() => {
                    this.showToast('Success', 'Article deleted successfully', 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to delete article: ' + error.body.message, 'error');
                });
        }
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;
        this.modalData = { ...this.modalData, [field]: event.target.value };
    }

    handleParentCategoryChange(event) {
        this.selectedParentCategoryId = event.target.value;
        this.selectedSubCategoryId = '';
        this.modalData.Category__c = this.selectedParentCategoryId;
    }

    handleSubCategoryChange(event) {
        this.selectedSubCategoryId = event.target.value;
        this.modalData.Category__c = this.selectedSubCategoryId || this.selectedParentCategoryId;
    }

    handleContentChange(event) {
        this.modalData = { ...this.modalData, Content__c: event.target.value };
    }

    handleCheckboxChange(event) {
        const field = event.target.dataset.field;
        this.modalData = { ...this.modalData, [field]: event.target.checked };
    }

    handleThumbnailUploadFinished(event) {
        const uploadedFiles = event.detail.files;
        if (uploadedFiles && uploadedFiles.length > 0) {
            const docId = uploadedFiles[0].documentId;
            getPublicFileUrl({ contentDocumentId: docId })
                .then(publicUrl => {
                    this.modalData = { ...this.modalData, Thumbnail_URL__c: publicUrl };
                    this.showToast('Success', 'Thumbnail uploaded and public link generated', 'success');
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to generate public link: ' + error.body.message, 'error');
                });
        }
    }

    handleFileUploadFinished(event) {
        const uploadedFiles = event.detail.files;
        if (uploadedFiles && uploadedFiles.length > 0) {
            const docId = uploadedFiles[0].documentId;
            getPublicFileUrl({ contentDocumentId: docId })
                .then(publicUrl => {
                    this.modalData = { ...this.modalData, File_URL__c: publicUrl };
                    this.showToast('Success', 'File uploaded and public link generated', 'success');
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to generate public link: ' + error.body.message, 'error');
                });
        }
    }

    handleVideoUploadFinished(event) {
        const uploadedFiles = event.detail.files;
        if (uploadedFiles && uploadedFiles.length > 0) {
            const docId = uploadedFiles[0].documentId;
            getPublicFileUrl({ contentDocumentId: docId })
                .then(publicUrl => {
                    this.modalData = { ...this.modalData, Video_URL__c: publicUrl };
                    this.showToast('Success', 'Video uploaded and public link generated', 'success');
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to generate public link: ' + error.body.message, 'error');
                });
        }
    }

    handleAddSubDoc() {
        this.subDocuments = [
            ...this.subDocuments,
            {
                id: Date.now().toString(),
                title: '',
                date: new Date().toISOString().substring(0, 10),
                url: ''
            }
        ];
    }

    handleSubDocChange(event) {
        const index = parseInt(event.target.dataset.index, 10);
        const field = event.target.dataset.field;
        const val = event.target.value;
        
        let docs = [...this.subDocuments];
        docs[index] = { ...docs[index], [field]: val };
        this.subDocuments = docs;
    }

    handleDeleteSubDoc(event) {
        const index = parseInt(event.target.dataset.index, 10);
        let docs = [...this.subDocuments];
        docs.splice(index, 1);
        this.subDocuments = docs;
    }

    handleSubDocUploadFinished(event) {
        const index = parseInt(event.target.dataset.index, 10);
        const uploadedFiles = event.detail.files;
        if (uploadedFiles && uploadedFiles.length > 0) {
            const docId = uploadedFiles[0].documentId;
            getPublicFileUrl({ contentDocumentId: docId })
                .then(publicUrl => {
                    let docs = [...this.subDocuments];
                    docs[index] = { ...docs[index], url: publicUrl };
                    this.subDocuments = docs;
                    this.showToast('Success', 'File uploaded and link populated', 'success');
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to generate public link: ' + error.body.message, 'error');
                });
        }
    }

    closeModal() {
        this.isModalOpen = false;
    }

    handleSave() {
        if (!this.modalData.Title__c) {
            this.showToast('Warning', 'Title is required.', 'warning');
            return;
        }
        if (!this.modalData.Category__c) {
            this.showToast('Warning', 'Category is required.', 'warning');
            return;
        }

        this.isSaving = true;
        
        // Remove unnecessary system fields before saving if present
        const toSave = { ...this.modalData };
        delete toSave.formattedDate;
        delete toSave.cardClass;
        delete toSave.statusClass;
        delete toSave.statusLabel;
        delete toSave.LastModifiedDate;

        const layout = this.currentLayoutType;
        if (layout === 'faqs') {
            toSave.Subtitle__c = '';
            toSave.Item_Type__c = 'FAQ';
            toSave.Icon__c = '';
            toSave.Thumbnail_URL__c = '';
            toSave.Video_URL__c = '';
            toSave.File_URL__c = '';
            toSave.External_Link__c = '';
            toSave.Version__c = '';
            toSave.Release_Date__c = null;
            toSave.File_Size__c = '';
            toSave.File_Type__c = '';
            toSave.Download_Label__c = '';
            toSave.Secondary_Action_Label__c = '';
            toSave.Secondary_Action_URL__c = '';
            toSave.Visibility_Role__c = 'All';
            toSave.Is_Quick_Link__c = false;
        } else if (layout === 'videos') {
            toSave.Content__c = '';
            toSave.Icon__c = '';
            toSave.File_URL__c = '';
            toSave.External_Link__c = '';
            toSave.Version__c = '';
            toSave.File_Size__c = '';
            toSave.File_Type__c = '';
            toSave.Download_Label__c = '';
            toSave.Secondary_Action_Label__c = '';
            toSave.Secondary_Action_URL__c = '';
        } else if (layout === 'downloads') {
            toSave.Icon__c = '';
            toSave.Video_URL__c = '';
        } else if (layout === 'user-manual') {
            toSave.Icon__c = '';
            toSave.Thumbnail_URL__c = '';
            toSave.Video_URL__c = '';
            toSave.File_URL__c = '';
            toSave.Version__c = '';
            toSave.Release_Date__c = null;
            toSave.File_Size__c = '';
            toSave.File_Type__c = '';
            toSave.Download_Label__c = '';
            toSave.Secondary_Action_Label__c = '';
            toSave.Secondary_Action_URL__c = '';
            toSave.Visibility_Role__c = 'All';
            toSave.Featured__c = false;
            toSave.Additional_Files__c = '';
        } else if (layout === 'feature-descriptions') {
            toSave.Icon__c = toSave.Icon__c || 'general';
            toSave.Content__c = '';
            toSave.Thumbnail_URL__c = '';
            toSave.Video_URL__c = '';
            toSave.File_URL__c = '';
            toSave.External_Link__c = '';
            toSave.Version__c = '';
            toSave.Release_Date__c = null;
            toSave.File_Size__c = '';
            toSave.File_Type__c = '';
            toSave.Download_Label__c = '';
            toSave.Secondary_Action_Label__c = '';
            toSave.Secondary_Action_URL__c = '';
            toSave.Visibility_Role__c = 'All';
            toSave.Is_Quick_Link__c = false;
            toSave.Featured__c = false;
            toSave.Additional_Files__c = JSON.stringify(this.subDocuments);
        } else {
            toSave.Additional_Files__c = '';
            toSave.Icon__c = '';
        }

        saveArticle({ article: toSave })
            .then(() => {
                this.showToast('Success', 'Article saved successfully', 'success');
                this.isModalOpen = false;
                this.isSaving = false;
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to save article: ' + error.body.message, 'error');
                this.isSaving = false;
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
